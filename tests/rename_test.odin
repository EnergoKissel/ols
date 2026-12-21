package tests

import "core:fmt"
import "core:testing"

import "src:common"

import test "src:testing"

@(test)
ast_prepare_rename_enum_field_list :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		Foo :: enum {
			a = 1,
		}

		main :: proc() {
			foo: Foo
			foo = .a{*}
		}
		`,
	}
	range := common.Range{start = {line = 8, character = 10}, end = {line = 8, character = 11}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_enum_field_list_with_constant :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		one :: 1

		Foo :: enum {
			a = on{*}e,
		}
		`,
	}

	range := common.Range{start = {line = 5, character = 7}, end = {line = 5, character = 10}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		Foo :: struct {
			bar: int,
		}

		main :: proc() {
			foo := Foo{
				b{*}ar = 1,
			}
		}
		`,
	}

	range := common.Range{start = {line = 8, character = 4}, end = {line = 8, character = 7}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_selector :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		Foo :: struct {
			bar: int,
		}

		main :: proc() {
			foo := Foo{}
			foo.ba{*}r = 1
		}
		`,
	}

	range := common.Range{start = {line = 8, character = 7}, end = {line = 8, character = 10}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		Foo :: struct {
			bar: int,
		}

		main :: proc() {
			foo := Fo{*}o{}
		}
		`,
	}

	range := common.Range{start = {line = 7, character = 10}, end = {line = 7, character = 13}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_type :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		Bar :: struct {}

		Foo :: struct {
			bar: B{*}ar,
		}
		`,
	}

	range := common.Range{start = {line = 5, character = 8}, end = {line = 5, character = 11}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_type_package :: proc (t: ^testing.T) {
	packages := make([dynamic]test.Package, context.temp_allocator)

	append(
		&packages,
		test.Package {
			pkg = "my_package",
			source = `package my_package
		My_Struct :: struct {}
		`,
		},
	)
	source := test.Source {
		main     = `package test
		import "my_package"

		Foo :: struct {
			bar: my_package.My_Stru{*}ct,
		}
		`,
		packages = packages[:],
	}

	range := common.Range{start = {line = 4, character = 19}, end = {line = 4, character = 28}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_union_type :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		Foo :: struct {
			bar: int,
		}
		
		Bar :: struct {}

		Foo_Bar :: union {
			Fo{*}o,
			Bar,
		}
		`,
	}

	range := common.Range{start = {line = 9, character = 3}, end = {line = 9, character = 6}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_symbol_behind_for :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test
		
		main :: proc() {
			foos := [5]int{1,2,3,4,5}
			for f{*}oo in foos {
			}
		}
		`,
	}

	range := common.Range{start = {line = 4, character = 7}, end = {line = 4, character = 10}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_symbol_behind_for_with_label :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test
		
		main :: proc() {
			foos := [5]int{1,2,3,4,5}
			my_for: for f{*}oo in foos {
			}
		}
		`,
	}

	range := common.Range{start = {line = 4, character = 15}, end = {line = 4, character = 18}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_enumerated_array :: proc (t: ^testing.T) {
	source := test.Source {
		main     = `package test

		Foo :: enum {
			A,
			B,
		}

		main :: proc() {
			foos := [Foo]Foo {
				.A{*} = .B,
			}
		}
		`,
	}

	range := common.Range{start = {line = 9, character = 5}, end = {line = 9, character = 6}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_ptr :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

		Foo :: struct {
			bar: ^Ba{*}r
		}

		Bar :: struct {}
		`,
	}

	range := common.Range{start = {line = 3, character = 9}, end = {line = 3, character = 12}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_enumerated_array :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

		Foo :: enum {
			A,
			B,
		}

		Bar :: struct {
			foos: [F{*}oo]int
		}
		`,
	}

	range := common.Range{start = {line = 8, character = 10}, end = {line = 8, character = 13}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_map :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

		Foo :: enum {
			A,
			B,
		}

		Bar :: struct {
			foos: map[F{*}oo]int
		}
		`,
	}

	range := common.Range{start = {line = 8, character = 13}, end = {line = 8, character = 16}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_dynamic_array :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

		Foo :: enum {
			A,
			B,
		}

		Bar :: struct {
			foos: [dynamic]Fo{*}o
		}
		`,
	}

	range := common.Range{start = {line = 8, character = 18}, end = {line = 8, character = 21}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
ast_prepare_rename_struct_field_bit_set :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

		Foo :: enum {
			A,
			B,
		}

		Bar :: struct {
			foos: bit_set[Fo{*}o]
		}
		`,
	}

	range := common.Range{start = {line = 8, character = 17}, end = {line = 8, character = 20}}
	test.expect_prepare_rename_range(t, &source, range)
}

@(test)
rename_proc :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

		upd{*}ate :: proc() {}

		main :: proc() {
			update()
		}
		`,
	}

	test.expect_rename_edit_count(t, &source, "heal", 2)
}

@(test)
rename_accepts_valid_names :: proc(t: ^testing.T) {
	// Builtins are ordinary identifiers in Odin, and `procs` only starts with a keyword
	for name in ([]string{"_heal", "heal2", "größe", "procs", "int", "len"}) {
		source := test.Source {
			main = `package test

			upd{*}ate :: proc() {}
			`,
		}

		test.expect_rename_edit_count(t, &source, name, 1)
	}
}

@(test)
rename_refuses_keywords :: proc(t: ^testing.T) {
	for name in ([]string{"proc", "in", "or_else", "context", "matrix", "asm"}) {
		source := test.Source {
			main = `package test

			upd{*}ate :: proc() {}
			`,
		}

		test.expect_rename_refused(t, &source, name, fmt.tprintf("cannot rename to %q: it is an Odin keyword", name))
	}
}

@(test)
rename_refuses_invalid_identifiers :: proc(t: ^testing.T) {
	for name in ([]string{"", " ", "1heal", "heal me", " heal", "heal\n", "heal-me", "foo.heal", "#heal", "$T", "\"heal\"", "heal//"}) {
		source := test.Source {
			main = `package test

			upd{*}ate :: proc() {}
			`,
		}

		test.expect_rename_refused(
			t,
			&source,
			name,
			fmt.tprintf("cannot rename to %q: it is not a valid Odin identifier", name),
		)
	}
}

@(test)
rename_refuses_blank_identifier :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

		upd{*}ate :: proc() {}
		`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"_",
		"cannot rename to \"_\": the blank identifier cannot be referenced",
	)
}
@(test)
rename_refuses_package_proc :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

upd{*}ate :: proc() {}

heal :: proc() {}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same package at test/main.odin:5:1",
	)
}

@(test)
rename_refuses_package_symbol_from_usage :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

update :: proc() {}

heal := 1

main :: proc() {
	upd{*}ate()
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same package at test/main.odin:5:1",
	)
}

@(test)
rename_refuses_package_other_file :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

upd{*}ate :: proc() {}
`,
		files = {{"other.odin", `package test

heal :: proc() {}
`}},
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same package at test/other.odin:3:1",
	)
}

@(test)
rename_refuses_package_declared_in_other_file :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	upd{*}ate()
}

heal :: proc() {}
`,
		files = {{"other.odin", `package test

update :: proc() {}
`}},
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same package at test/main.odin:7:1",
	)
}

@(test)
rename_refuses_package_private :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

upd{*}ate :: proc() {}
`,
		files = {{"other.odin", `package test

@(private)
heal :: proc() {}
`}},
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same package at test/other.odin:4:1",
	)
}

@(test)
rename_refuses_package_foreign_block :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

foreign import lib "system:c"

upd{*}ate :: proc() {}

foreign lib {
	heal :: proc() ---
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same package at test/main.odin:8:2",
	)
}

@(test)
rename_refuses_imported_package_symbol :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

import "foo"

main :: proc() {
	foo.upd{*}ate()
}
`,
		packages = {{pkg = "foo", source = `package foo

update :: proc() {}

heal :: proc() {}
`}},
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same package at test/foo/package.odin:5:1",
	)
}

@(test)
rename_accepts_name_of_imported_package_symbol :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

import "foo"

upd{*}ate :: proc() {
	foo.heal()
}
`,
		packages = {{pkg = "foo", source = `package foo

heal :: proc() {}
`}},
	}

	test.expect_rename_edit_count(t, &source, "heal", 1)
}

@(test)
rename_refuses_file_private :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

@(private = "file")
upd{*}ate :: proc() {}

@(private = "file")
heal :: proc() {}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"heal",
		"cannot rename to \"heal\": the name is already declared in the same file at test/main.odin:7:1",
	)
}

@(test)
rename_accepts_file_private_to_package_name :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

@(private = "file")
upd{*}ate :: proc() {}
`,
		files = {{"other.odin", `package test

heal :: proc() {}
`}},
	}

	test.expect_rename_edit_count(t, &source, "heal", 1)
}

@(test)
rename_accepts_package_to_file_private_name_in_other_file :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

upd{*}ate :: proc() {}
`,
		files = {{"other.odin", `package test

@(private = "file")
heal :: proc() {}
`}},
	}

	test.expect_rename_edit_count(t, &source, "heal", 1)
}

@(test)
rename_accepts_package_same_name :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

upd{*}ate :: proc() {}

main :: proc() {
	update()
}
`,
	}

	test.expect_rename_edit_count(t, &source, "update", 2)
}

@(test)
rename_accepts_package_to_local_name_elsewhere :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

upd{*}ate :: proc() {}

main :: proc() {
	heal := 1
}
`,
	}

	test.expect_rename_edit_count(t, &source, "heal", 1)
}

@(test)
rename_refuses_local :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	fo{*}o := 1
	bar := foo
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:5:2",
	)
}

@(test)
rename_refuses_local_from_usage :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	bar := 1
	foo := 2
	baz := fo{*}o
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:4:2",
	)
}

@(test)
rename_refuses_local_later_constant :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	fo{*}o := 1
	bar :: 2
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:5:2",
	)
}

@(test)
rename_refuses_local_in_when :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	fo{*}o := 1
	when true {
		bar := 2
	}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:6:3",
	)
}

@(test)
rename_accepts_local_in_other_when_branch :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	when true {
		fo{*}o := 1
	} else when false {
		bar := 2
	} else {
		bar := 3
	}
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_accepts_local_nested_block :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	fo{*}o := 1
	{
		bar := 2
	}
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_accepts_local_outer_block :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	bar := 2
	{
		fo{*}o := 1
	}
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_accepts_local_to_package_name :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

bar :: 1

main :: proc() {
	fo{*}o := 1
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_accepts_local_same_name :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	fo{*}o := 1
	bar := foo
}
`,
	}

	test.expect_rename_edit_count(t, &source, "foo", 2)
}

@(test)
rename_refuses_local_in_case :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	switch 1 {
	case 1:
		fo{*}o := 1
		bar := 2
	}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:7:3",
	)
}

@(test)
rename_accepts_local_in_other_case :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	switch 1 {
	case 1:
		fo{*}o := 1
	case 2:
		bar := 2
	}
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_refuses_type_switch_variable :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	value: any
	switch fo{*}o in value {
	case int:
		bar := 1
	}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:7:3",
	)
}

@(test)
rename_refuses_local_to_type_switch_variable :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	value: any
	switch bar in value {
	case int:
		fo{*}o := 1
	}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:5:9",
	)
}

@(test)
rename_refuses_range_variable :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	values: []int
	for fo{*}o, bar in values {}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:5:11",
	)
}

@(test)
rename_accepts_range_variable_to_body_local :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	for fo{*}o in 0 ..< 2 {
		bar := 1
	}
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_refuses_for_init :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	for fo{*}o, bar := 1, 2; foo < bar; foo += 1 {}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:4:11",
	)
}

@(test)
rename_refuses_if_init :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	if fo{*}o, bar := 1, 2; foo < bar {}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:4:10",
	)
}

@(test)
rename_refuses_switch_init :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	switch fo{*}o, bar := 1, 2; foo {}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:4:14",
	)
}

@(test)
rename_refuses_parameter :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

update :: proc(fo{*}o: int, bar: int) {}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same procedure signature at test/main.odin:3:26",
	)
}

@(test)
rename_refuses_parameter_to_result :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

update :: proc(fo{*}o: int) -> (bar: int) {
	return foo
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same procedure signature at test/main.odin:3:30",
	)
}

@(test)
rename_accepts_parameter_to_body_local :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

update :: proc(fo{*}o: int) {
	bar := foo
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 2)
}

@(test)
rename_refuses_label :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	fo{*}o: for {
		break foo
	}
	bar: for {
		break bar
	}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same procedure at test/main.odin:7:2",
	)
}

@(test)
rename_refuses_nested_label :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	bar: for {
		fo{*}o: for {
			break foo
		}
	}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same procedure at test/main.odin:4:2",
	)
}

@(test)
rename_accepts_label_to_local :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	bar := 1
	fo{*}o: for {
		break foo
	}
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 2)
}

@(test)
rename_accepts_label_to_label_in_nested_proc :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	fo{*}o: for {
		break foo
	}
	nested :: proc() {
		bar: for {
			break bar
		}
	}
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 2)
}

@(test)
rename_refuses_struct_field :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: struct {
	fo{*}o: int,
	bar: int,
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same struct at test/main.odin:5:2",
	)
}

@(test)
rename_refuses_struct_field_from_usage :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: struct {
	foo, bar: int,
}

main :: proc() {
	value: Foo
	value.fo{*}o = 1
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same struct at test/main.odin:4:7",
	)
}

@(test)
rename_refuses_local_struct_field :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	Foo :: struct {
		fo{*}o: int,
		bar: int,
	}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same struct at test/main.odin:6:3",
	)
}

@(test)
rename_refuses_imported_struct_field :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

import "foo"

main :: proc() {
	value: foo.Foo
	value.fo{*}o = 1
}
`,
		packages = {{pkg = "foo", source = `package foo

Foo :: struct {
	foo, bar: int,
}
`}},
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same struct at test/foo/package.odin:4:7",
	)
}

@(test)
rename_accepts_struct_field_to_other_struct_field :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: struct {
	fo{*}o: int,
}

Bar :: struct {
	bar: int,
}
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_accepts_struct_field_to_package_name :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: struct {
	fo{*}o: int,
}

bar :: 1
`,
	}

	test.expect_rename_edit_count(t, &source, "bar", 1)
}

@(test)
rename_accepts_struct_field_same_name :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: struct {
	fo{*}o: int,
	bar: int,
}
`,
	}

	test.expect_rename_edit_count(t, &source, "foo", 1)
}

@(test)
rename_refuses_enum_member :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: enum {
	A{*}a,
	Bb,
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"Bb",
		"cannot rename to \"Bb\": the name is already declared in the same enum at test/main.odin:5:2",
	)
}

@(test)
rename_refuses_enum_member_with_value :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: enum {
	A{*}a = 1,
	Bb = 2,
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"Bb",
		"cannot rename to \"Bb\": the name is already declared in the same enum at test/main.odin:5:2",
	)
}

@(test)
rename_refuses_imported_enum_member :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

import "foo"

main :: proc() {
	value := foo.Foo.A{*}a
}
`,
		packages = {{pkg = "foo", source = `package foo

Foo :: enum {
	Aa,
	Bb,
}
`}},
	}

	test.expect_rename_refused(
		t,
		&source,
		"Bb",
		"cannot rename to \"Bb\": the name is already declared in the same enum at test/foo/package.odin:5:2",
	)
}

@(test)
rename_refuses_bit_field_member :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: bit_field u8 {
	fo{*}o: u8 | 4,
	bar: u8 | 4,
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same bit_field at test/main.odin:5:2",
	)
}

@(test)
rename_accepts_enum_member_to_package_name :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: enum {
	A{*}a,
}

Bb :: 1
`,
	}

	test.expect_rename_edit_count(t, &source, "Bb", 1)
}

@(test)
rename_refuses_unroll_range_variable :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

main :: proc() {
	values: [2]int
	#unroll for fo{*}o, bar in values {}
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same scope at test/main.odin:5:19",
	)
}

@(test)
rename_refuses_struct_field_to_poly_parameter :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

Foo :: struct($T: typeid) {
	fo{*}o: T,
}
`,
	}

	test.expect_rename_refused(
		t,
		&source,
		"T",
		"cannot rename to \"T\": the name is already declared in the same struct at test/main.odin:3:16",
	)
}

@(test)
rename_refuses_imported_bit_field_member :: proc(t: ^testing.T) {
	source := test.Source {
		main = `package test

import "foo"

main :: proc() {
	value: foo.Foo
	value.fo{*}o = 1
}
`,
		packages = {{pkg = "foo", source = `package foo

Foo :: bit_field u8 {
	foo: u8 | 4,
	bar: u8 | 4,
}
`}},
	}

	test.expect_rename_refused(
		t,
		&source,
		"bar",
		"cannot rename to \"bar\": the name is already declared in the same bit_field at test/foo/package.odin:5:2",
	)
}
