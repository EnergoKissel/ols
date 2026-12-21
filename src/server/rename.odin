package server

import "base:runtime"

import "core:fmt"
import "core:log"
import "core:odin/ast"
import "core:odin/tokenizer"
import "core:strings"

import "src:common"

// `_` is rejected as well: it declares nothing, so every reference to the renamed symbol would stop compiling.
// Builtin names such as `int` or `len` are not reserved in Odin and stay allowed.
check_rename_name :: proc(name: string) -> (refusal: string, ok: bool) {
	if name == "_" {
		return "cannot rename to \"_\": the blank identifier cannot be referenced", false
	}

	t: tokenizer.Tokenizer
	tokenizer.init(&t, name, "", common.parser_warning_handler)
	token := tokenizer.scan(&t)

	if token.text == name && tokenizer.is_keyword(token.kind) {
		return fmt.tprintf("cannot rename to %q: it is an Odin keyword", name), false
	}
	if token.text != name || token.kind != .Ident {
		return fmt.tprintf("cannot rename to %q: it is not a valid Odin identifier", name), false
	}

	return "", true
}

// When the rename is refused, `refusal` holds the message to show to the user
get_rename :: proc(
	document: ^Document,
	new_text: string,
	position: common.Position,
) -> (
	workspace: WorkspaceEdit,
	refusal: string,
	ok: bool,
) {
	refusal, ok = check_rename_name(new_text)
	if !ok {
		return
	}

	locations: []common.Location
	declaration: common.Location
	found := false
	if common.config.enable_compiler_semantics {
		locations, found = semantics_references(document, position, current_file_only = false, include_declaration = true)
		if found {
			declaration, _ = semantics_definition(document, position)
		}
	}
	if !found {
		ast_context := make_ast_context(
			document.ast,
			document.imports,
			document.package_name,
			document.uri.uri,
			document.fullpath,
			context.temp_allocator,
		)

		position_context, ok := get_document_position_context(document, position, .Hover)
		if !ok {
			log.warn("Failed to get position context")
			return {}, "", false
		}

		ast_context.position_hint = position_context.hint
		ast_context.current_package = ast_context.document_package

		get_globals(document.ast, &ast_context)
		get_locals(&ast_context, &position_context)

		if symbol, _, ok := prepare_references(document, &ast_context, &position_context); ok {
			declaration = {
				uri   = symbol.uri,
				range = symbol.range,
			}
		}

		locations, _ = resolve_references(document, &ast_context, &position_context)
	}

	if conflict, has_conflict := find_rename_conflict(document, declaration, new_text); has_conflict {
		return {}, rename_conflict_message(new_text, conflict), false
	}

	changes := make(map[string][dynamic]TextEdit, 0, context.temp_allocator)

	for location in locations {
		edits: ^[dynamic]TextEdit

		if edits = &changes[location.uri]; edits == nil {
			changes[strings.clone(location.uri, context.temp_allocator)] = make(
				[dynamic]TextEdit,
				context.temp_allocator,
			)
			edits = &changes[location.uri]
		}

		append(edits, TextEdit{newText = new_text, range = location.range})
	}

	workspace.changes = make(map[string][]TextEdit, len(changes), context.temp_allocator)

	for k, v in changes {
		workspace.changes[k] = v[:]
	}

	return workspace, "", true
}


get_prepare_rename :: proc(document: ^Document, position: common.Position) -> (common.Range, bool) {
	ast_context := make_ast_context(
		document.ast,
		document.imports,
		document.package_name,
		document.uri.uri,
		document.fullpath,
		context.temp_allocator,
	)

	position_context, ok := get_document_position_context(document, position, .Hover)
	if !ok {
		log.warn("Failed to get position context")
		return {}, false
	}
	ast_context.position_hint = position_context.hint
	ast_context.current_package = ast_context.document_package

	get_globals(document.ast, &ast_context)
	get_locals(&ast_context, &position_context)

	symbol, ok2 := prepare_rename(document, &ast_context, &position_context)
	return symbol.range, ok2
}

get_struct_field_type_position :: proc(
	ast_context: ^AstContext, position_context: ^DocumentPositionContext, node: ^ast.Expr
) -> (Symbol, bool) {
	#partial switch v in node.derived {
	case ^ast.Ident:
		symbol := Symbol {
			range = common.get_token_range(node, ast_context.file.src),
		}
		return symbol, true
	case ^ast.Selector_Expr:
		symbol := Symbol {
			range = common.get_token_range(v.field, ast_context.file.src),
		}
		return symbol, true
	case ^ast.Pointer_Type:
		return get_struct_field_type_position(ast_context, position_context, v.elem)
	}
	return {}, false
}

// For preparing the rename, we want to position of the token within the current file,
// not the position of the declaration
prepare_rename :: proc(
	document: ^Document,
	ast_context: ^AstContext,
	position_context: ^DocumentPositionContext,
) -> (
	symbol: Symbol,
	ok: bool,
) {
	ok = false
	pkg := ""

	if position_context.label != nil && position_in_node(position_context.label, position_context.position) {
		symbol = Symbol {
			range = common.get_token_range(position_context.label, ast_context.file.src),
		}
		return symbol, true
	} else if position_context.struct_type != nil {
		found := false
		done_struct: for field in position_context.struct_type.fields.list {
			for name in field.names {
				if position_in_node(name, position_context.position) {
					symbol = Symbol {
						range = common.get_token_range(name, ast_context.file.src),
					}
					found = true
					break done_struct
				}
			}
			if position_in_node(field.type, position_context.position) {
				node := get_desired_expr(field.type, position_context.position)
				symbol, ok = get_struct_field_type_position(ast_context, position_context, node)
				if !ok {
					return
				}

				found = true
				break done_struct
			}
		}
		if !found {
			return
		}
	} else if position_context.enum_type != nil {
		found := false
		done_enum: for field in position_context.enum_type.fields {
			if ident, ok := field.derived.(^ast.Ident); ok {
				if position_in_node(ident, position_context.position) {
					symbol = Symbol {
						range = common.get_token_range(ident, ast_context.file.src),
					}
					found = true
					break done_enum
				}
			} else if value, ok := field.derived.(^ast.Field_Value); ok {
				if position_in_node(value.field, position_context.position) {
					symbol = Symbol {
						range = common.get_token_range(value.field, ast_context.file.src),
					}
					found = true
					break done_enum
				} else if position_in_node(value.value, position_context.position) {
					symbol = Symbol {
						range = common.get_token_range(value.value, ast_context.file.src),
					}
					found = true
					break done_enum
				}
			}
		}
		if !found {
			return
		}
	} else if position_context.bitset_type != nil {
		if position_in_node(position_context.bitset_type.elem, position_context.position) {
			symbol = Symbol {
				range = common.get_token_range(position_context.bitset_type.elem, ast_context.file.src)
			}
			return symbol, true
		}
		return
	} else if position_context.union_type != nil {
		found := false
		for variant in position_context.union_type.variants {
			if position_in_node(variant, position_context.position) {
				symbol = Symbol {
					range = common.get_token_range(variant, ast_context.file.src),
				}
				found = true
				break
			}
		}
		if !found {
			return
		}

	} else if position_context.implicit {
		range := common.get_token_range(position_context.implicit_selector_expr, ast_context.file.src)
		// Skip the `.`
		range.start.character += 1
		symbol = Symbol{
			range = range,
		}
	} else if position_context.field_value != nil &&
	   position_context.comp_lit != nil &&
	   !is_expr_basic_lit(position_context.field_value.field) &&
	   position_in_node(position_context.field_value.field, position_context.position) {
		symbol = Symbol {
			range = common.get_token_range(position_context.field_value.field, ast_context.file.src)
		}
	} else if position_context.selector_expr != nil {
		if position_in_node(position_context.selector, position_context.position) &&
		   position_context.identifier != nil {
			ident := position_context.identifier.derived.(^ast.Ident)

			symbol, ok = resolve_location_identifier(ast_context, ident^)

			if !ok {
				return
			}
		} else {
			symbol, ok = resolve_location_selector(ast_context, position_context.selector_expr)
			if selector, ok := position_context.selector_expr.derived.(^ast.Selector_Expr); ok {
				symbol.range = common.get_token_range(selector.field.expr_base, ast_context.file.src)
			}
		}
	} else if position_context.identifier != nil {
		ident := position_context.identifier.derived.(^ast.Ident)

		symbol = Symbol {
			range = common.get_token_range(position_context.identifier^, ast_context.file.src)
		}
	} else {
		return
	}

	return symbol, true
}
