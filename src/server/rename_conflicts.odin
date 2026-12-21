package server

import "core:fmt"
import "core:odin/ast"
import "core:strings"

import "src:common"

RenameConflict :: struct {
	scope:    string,
	location: common.Location,
}

@(private = "file")
RenameScopeSearch :: struct {
	document: ^Document,
	offset:   int, // of the declaration being renamed
	new_name: string,
	conflict: Maybe(RenameConflict),
}

rename_conflict_message :: proc(new_name: string, conflict: RenameConflict) -> string {
	return fmt.tprintf(
		"cannot rename to \"%s\": the name is already declared in the same %s at %s:%d:%d",
		new_name,
		conflict.scope,
		common.uri_to_path(conflict.location.uri, context.temp_allocator),
		conflict.location.range.start.line + 1,
		conflict.location.range.start.character + 1,
	)
}

// Finds a declaration of `new_name` that the compiler would report as a redeclaration if the symbol declared at
// `declaration` had that name. Declarations that would only shadow, or be shadowed by, the symbol are not conflicts.
find_rename_conflict :: proc(
	document: ^Document,
	declaration: common.Location,
	new_name: string,
) -> (
	conflict: RenameConflict,
	found: bool,
) {
	if !strings.equal_fold(declaration.uri, document.uri.uri) {
		return find_indexed_rename_conflict(document, declaration, new_name)
	}

	offset := common.get_absolute_position(
		declaration.range.start,
		document.text[:document.used_text],
	) or_return

	for global in collect_globals(document.ast) {
		if global.name_expr.pos.offset == offset {
			if global.name == new_name {
				return
			}
			return find_package_rename_conflict(document, declaration.uri, new_name, global.private == .File)
		}
	}

	search := RenameScopeSearch {
		document = document,
		offset   = offset,
		new_name = new_name,
	}
	visitor := ast.Visitor {
		data  = &search,
		visit = visit_rename_scope,
	}
	for decl in document.ast.decls {
		ast.walk(&visitor, decl)
	}

	return search.conflict.?
}

// File private declarations live in the scope of their file, and may share a name with one in the package scope
@(private = "file")
find_package_rename_conflict :: proc(
	document: ^Document,
	uri: string,
	new_name: string,
	file_private: bool,
) -> (
	conflict: RenameConflict,
	found: bool,
) {
	pkg := get_package_from_filepath(common.uri_to_path(uri, context.temp_allocator))
	scope := "file" if file_private else "package"

	// The index only knows the document as it was last saved
	if pkg == document.package_name {
		for global in collect_globals(document.ast) {
			if global.name == new_name && (global.private == .File) == file_private {
				range := common.get_token_range(global.name_expr, document.ast.src)
				return {scope, {uri = document.uri.uri, range = range}}, true
			}
		}
	}

	if file_private {
		return
	}

	symbol := memory_index_lookup(&indexer.index, new_name, pkg) or_return
	if .PrivateFile in symbol.flags || strings.equal_fold(symbol.uri, document.uri.uri) {
		return
	}
	return {scope, {uri = symbol.uri, range = symbol.range}}, true
}

@(private = "file")
find_indexed_rename_conflict :: proc(
	document: ^Document,
	declaration: common.Location,
	new_name: string,
) -> (
	conflict: RenameConflict,
	found: bool,
) {
	pkg := get_package_from_filepath(common.uri_to_path(declaration.uri, context.temp_allocator))
	symbols := indexer.index.collection.packages[pkg] or_return

	for _, symbol in symbols.symbols {
		if !strings.equal_fold(symbol.uri, declaration.uri) {
			continue
		}

		if symbol.range == declaration.range {
			if symbol.name == new_name {
				return
			}
			return find_package_rename_conflict(document, declaration.uri, new_name, .PrivateFile in symbol.flags)
		}

		names: []string
		ranges: []common.Range
		scope: string
		#partial switch v in symbol.value {
		case SymbolStructValue:
			names, ranges, scope = v.names, v.ranges, "struct"
		case SymbolEnumValue:
			names, ranges, scope = v.names, v.ranges, "enum"
		case SymbolBitFieldValue:
			names, ranges, scope = v.names, v.ranges, "bit_field"
		}

		for range in ranges {
			if range != declaration.range {
				continue
			}
			for name, i in names {
				if name == new_name && ranges[i] != declaration.range {
					return {scope, {uri = symbol.uri, range = ranges[i]}}, true
				}
			}
			return
		}
	}

	return
}

@(private = "file")
visit_rename_scope :: proc(visitor: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
	search := cast(^RenameScopeSearch)visitor.data
	if node == nil || search.conflict != nil {
		return nil
	}

	names := make([dynamic]^ast.Expr, context.temp_allocator)

	#partial switch n in node.derived {
	case ^ast.Struct_Type:
		append_field_names(&names, n.poly_params)
		append_field_names(&names, n.fields)
		check_rename_scope(search, names[:], "struct")
	case ^ast.Enum_Type:
		check_rename_scope(search, n.fields, "enum")
	case ^ast.Bit_Field_Type:
		for field in n.fields {
			append(&names, field.name)
		}
		check_rename_scope(search, names[:], "bit_field")
	case ^ast.Union_Type:
		append_field_names(&names, n.poly_params)
		check_rename_scope(search, names[:], "union")
	case ^ast.Proc_Type:
		append_field_names(&names, n.params)
		append_field_names(&names, n.results)
		check_rename_scope(search, names[:], "procedure signature")
	case ^ast.Proc_Lit:
		// Labels are unique within the whole procedure, regardless of blocks
		append_labels(&names, n.body)
		check_rename_scope(search, names[:], "procedure")
	case ^ast.Block_Stmt:
		append_declared_names(&names, n.stmts, search.offset)
		check_rename_scope(search, names[:], "scope")
	case ^ast.Case_Clause:
		append_declared_names(&names, n.body, search.offset)
		check_rename_scope(search, names[:], "scope")
	case ^ast.If_Stmt:
		append_declared_names(&names, {n.init}, search.offset)
		check_rename_scope(search, names[:], "scope")
	case ^ast.For_Stmt:
		append_declared_names(&names, {n.init}, search.offset)
		check_rename_scope(search, names[:], "scope")
	case ^ast.Switch_Stmt:
		append_declared_names(&names, {n.init}, search.offset)
		check_rename_scope(search, names[:], "scope")
	case ^ast.Range_Stmt:
		check_rename_scope(search, n.vals, "scope")
	case ^ast.Unroll_Range_Stmt:
		check_rename_scope(search, {n.val0, n.val1}, "scope")
	case ^ast.Type_Switch_Stmt:
		// Unlike in other statements, the variable is declared in the scope of each case and not around them
		if n.tag == nil || n.body == nil {
			break
		}
		tag, is_assign := n.tag.derived.(^ast.Assign_Stmt)
		body, is_block := n.body.derived.(^ast.Block_Stmt)
		if !is_assign || !is_block {
			break
		}
		for stmt in body.stmts {
			if clause, ok := stmt.derived.(^ast.Case_Clause); ok {
				clear(&names)
				append(&names, ..tag.lhs)
				append_declared_names(&names, clause.body, search.offset)
				check_rename_scope(search, names[:], "scope")
			}
		}
	}

	return visitor
}

@(private = "file")
check_rename_scope :: proc(search: ^RenameScopeSearch, names: []^ast.Expr, scope: string) {
	declared := false
	existing: ^ast.Ident

	for name in names {
		ident := get_declared_ident(name)
		if ident == nil {
			continue
		}
		if name.pos.offset == search.offset || ident.pos.offset == search.offset {
			declared = true
			if ident.name == search.new_name {
				return
			}
		} else if existing == nil && ident.name == search.new_name {
			existing = ident
		}
	}

	if declared && existing != nil && search.conflict == nil {
		range := common.get_token_range(existing, search.document.ast.src)
		search.conflict = RenameConflict{scope, {uri = search.document.uri.uri, range = range}}
	}
}

@(private = "file")
get_declared_ident :: proc(name: ^ast.Expr) -> ^ast.Ident {
	if name == nil {
		return nil
	}

	#partial switch n in name.derived {
	case ^ast.Ident:
		return n
	case ^ast.Poly_Type:
		return n.type
	case ^ast.Unary_Expr:
		return get_declared_ident(n.expr)
	case ^ast.Field_Value:
		return get_declared_ident(n.field)
	}
	return nil
}

@(private = "file")
append_field_names :: proc(names: ^[dynamic]^ast.Expr, fields: ^ast.Field_List) {
	if fields == nil {
		return
	}
	for field in fields.list {
		append(names, ..field.names)
	}
}

@(private = "file")
append_declared_names :: proc(names: ^[dynamic]^ast.Expr, stmts: []^ast.Stmt, offset: int) {
	for stmt in stmts {
		if stmt == nil {
			continue
		}

		#partial switch n in stmt.derived {
		case ^ast.Value_Decl:
			append(names, ..n.names)
		case ^ast.Foreign_Block_Decl:
			if n.body == nil {
				continue
			}
			if block, ok := n.body.derived.(^ast.Block_Stmt); ok {
				append_declared_names(names, block.stmts, offset)
			}
		case ^ast.When_Stmt:
			// The branches declare into the surrounding scope, but only one of them is ever compiled
			if n.body == nil {
				continue
			}
			in_body := position_in_node(n.body, offset)
			in_else := position_in_node(n.else_stmt, offset)
			if block, ok := n.body.derived.(^ast.Block_Stmt); ok && !in_else {
				append_declared_names(names, block.stmts, offset)
			}
			if n.else_stmt == nil || in_body {
				continue
			}
			if block, ok := n.else_stmt.derived.(^ast.Block_Stmt); ok {
				append_declared_names(names, block.stmts, offset)
			} else {
				append_declared_names(names, {n.else_stmt}, offset)
			}
		}
	}
}

@(private = "file")
append_labels :: proc(names: ^[dynamic]^ast.Expr, body: ^ast.Stmt) {
	visitor := ast.Visitor {
		data = names,
		visit = proc(visitor: ^ast.Visitor, node: ^ast.Node) -> ^ast.Visitor {
			if node == nil {
				return nil
			}

			label: ^ast.Expr
			#partial switch n in node.derived {
			case ^ast.Proc_Lit:
				return nil
			case ^ast.Block_Stmt:
				label = n.label
			case ^ast.If_Stmt:
				label = n.label
			case ^ast.For_Stmt:
				label = n.label
			case ^ast.Range_Stmt:
				label = n.label
			case ^ast.Unroll_Range_Stmt:
				label = n.label
			case ^ast.Switch_Stmt:
				label = n.label
			case ^ast.Type_Switch_Stmt:
				label = n.label
			}
			if label != nil {
				append(cast(^[dynamic]^ast.Expr)visitor.data, label)
			}
			return visitor
		},
	}
	ast.walk(&visitor, body)
}
