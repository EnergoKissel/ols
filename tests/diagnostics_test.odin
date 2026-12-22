package tests

import "core:strings"
import "core:testing"

import "src:common"
import "src:server"

@(private = "file")
capture_write :: proc(ctx: rawptr, data: []byte) -> (int, int) {
	strings.write_bytes(cast(^strings.Builder)ctx, data)
	return len(data), 0
}

@(private = "file")
expect_published :: proc(
	t: ^testing.T,
	output: ^strings.Builder,
	expected: []string,
	completed: []string = nil,
	loc := #caller_location,
) {
	strings.builder_reset(output)
	writer := server.make_writer(capture_write, output)
	server.push_diagnostics(&writer, completed)

	text := strings.to_string(output^)
	testing.expect_value(t, strings.count(text, "publishDiagnostics"), len(expected), loc)
	for part in expected {
		index := strings.index(text, part)
		testing.expectf(t, index >= 0, "expected %q in %q", part, text, loc = loc)
		text = text[max(index, 0):]
	}
}

@(test)
diagnostics_publish_sequence :: proc(t: ^testing.T) {
	diagnostics_test_guard()

	previous := common.config.enable_diagnostics
	common.config.enable_diagnostics = true
	defer common.config.enable_diagnostics = previous

	defer {
		for &by_uri in server.diagnostics {
			for uri, list in by_uri {
				for diagnostic in list {
					delete(diagnostic.message)
					delete(diagnostic.code)
				}
				delete(list)
				delete(uri)
			}
			delete(by_uri)
			by_uri = nil
		}
		for uri in server.published_diagnostics {
			delete(uri)
		}
		delete(server.published_diagnostics)
		server.published_diagnostics = nil
	}

	A :: "file:///a.odin"
	B :: "file:///b.odin"
	A_EMPTY :: `"uri": "file:///a.odin", "diagnostics": []`
	B_EMPTY :: `"uri": "file:///b.odin", "diagnostics": []`
	A_ERROR :: `"uri": "file:///a.odin", "diagnostics": [{`
	B_ERROR :: `"uri": "file:///b.odin", "diagnostics": [{`

	error :: proc(uri, message: string) -> server.File_Diagnostic {
		return {uri, {severity = .Error, code = "checker", message = message}}
	}

	output := strings.builder_make()
	defer strings.builder_destroy(&output)

	// A clean check is only visible through the file it was made for
	expect_published(t, &output, {})
	expect_published(t, &output, {A_EMPTY}, completed = {A})
	expect_published(t, &output, {A_EMPTY}, completed = {A})

	// The checked file comes last, so everything else has arrived by then
	server.replace_diagnostics(.Check, {error(A, "one"), error(B, "two")})
	expect_published(t, &output, {B_ERROR, A_ERROR}, completed = {A})
	expect_published(t, &output, {})

	// The same results again are only published for the checked file
	server.replace_diagnostics(.Check, {error(A, "one"), error(B, "two")})
	expect_published(t, &output, {A_ERROR}, completed = {A})

	server.replace_diagnostics(.Check, {error(A, "changed"), error(B, "two")})
	expect_published(t, &output, {A_ERROR})

	// A file that became clean is published empty once
	server.replace_diagnostics(.Check, {error(A, "changed")})
	expect_published(t, &output, {B_EMPTY, A_ERROR}, completed = {A})
	expect_published(t, &output, {})

	server.forget_published_diagnostics(A)
	server.forget_published_diagnostics(B)
	expect_published(t, &output, {A_ERROR})
	expect_published(t, &output, {})
}
