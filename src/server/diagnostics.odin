package server

import "src:common"
import "core:hash"
import "core:log"
import "core:mem"
import "core:slice"
import "core:strings"
import "core:sync"

import "src:spall"

DiagnosticType :: enum {
	Syntax,
	Unused,
	Check,
	Inactive,
}

diagnostics: [DiagnosticType]map[string][dynamic]Diagnostic
diagnostic_mutex: sync.Mutex

// The hash of what the client was last sent for each uri, without the ones that were last sent empty
published_diagnostics: map[string]u64
// Held while sending as well, so that an older state cannot be sent after a newer one
publish_mutex: sync.Mutex

File_Diagnostic :: struct {
	uri:        string,
	diagnostic: Diagnostic,
}

@(private = "file")
remove_diagnostics_locked :: proc(type: DiagnosticType, uri: string) {
	spall.trace(#procedure, uri)

	diagnostic_type := &diagnostics[type]
	if diagnostic_type == nil {
		log.errorf("Diagnostic type did not exist: %v", type)
		return
	}

	diagnostic_array := &diagnostic_type[uri]

	if diagnostic_array == nil {
		return
	}

	for diagnostic in diagnostic_array {
		delete(diagnostic.message)
		delete(diagnostic.code)
		if diagnostic.tags != nil {
			delete(diagnostic.tags)
		}
	}

	clear(diagnostic_array)
}

add_diagnostics :: proc(type: DiagnosticType, uri: string, diagnostic: Diagnostic) {
	sync.lock(&diagnostic_mutex)
	defer sync.unlock(&diagnostic_mutex)

	add_diagnostics_locked(type, uri, diagnostic)
}

@(private = "file")
add_diagnostics_locked :: proc(type: DiagnosticType, uri: string, diagnostic: Diagnostic) {
	spall.trace(#procedure, uri)

	if !common.config.enable_diagnostics {
		return
	}

	diagnostic_type := &diagnostics[type]

	if diagnostic_type == nil {
		log.errorf("Diagnostic type did not exist: %v", type)
		return
	}

	diagnostic_array := &diagnostic_type[uri]

	if diagnostic_array == nil {
		diagnostic_type[strings.clone(uri)] = make([dynamic]Diagnostic)
		diagnostic_array = &diagnostic_type[uri]
	}

	diagnostic := diagnostic

	diagnostic.message = strings.clone(diagnostic.message)
	diagnostic.code = strings.clone(diagnostic.code)
	if diagnostic.tags != nil {
		diagnostic.tags = slice.clone(diagnostic.tags)
	}

	append(diagnostic_array, diagnostic)
}

remove_diagnostics :: proc(type: DiagnosticType, uri: string) {
	sync.lock(&diagnostic_mutex)
	defer sync.unlock(&diagnostic_mutex)

	remove_diagnostics_locked(type, uri)
}

clear_diagnostics :: proc(type: DiagnosticType) {
	sync.lock(&diagnostic_mutex)
	defer sync.unlock(&diagnostic_mutex)

	clear_diagnostics_locked(type)
}

replace_diagnostics :: proc(type: DiagnosticType, results: []File_Diagnostic) {
	sync.lock(&diagnostic_mutex)
	defer sync.unlock(&diagnostic_mutex)

	clear_diagnostics_locked(type)
	for result in results {
		add_diagnostics_locked(type, result.uri, result.diagnostic)
	}
}

@(private = "file")
clear_diagnostics_locked :: proc(type: DiagnosticType) {
	diagnostic_type := &diagnostics[type]

	if diagnostic_type == nil {
		log.errorf("Diagnostic type did not exist: %v", type)
		return
	}

	for _, &diagnostic_array in diagnostic_type {
		for diagnostic in diagnostic_array {
			delete(diagnostic.message)
			delete(diagnostic.code)
			delete(diagnostic.tags)
		}
		clear(&diagnostic_array)
	}
}

get_merged_diagnostics :: proc() -> map[string][dynamic]Diagnostic {
	sync.lock(&diagnostic_mutex)
	defer sync.unlock(&diagnostic_mutex)

	merged_diagnostics := make(map[string][dynamic]Diagnostic, context.temp_allocator)

	for diagnostic_type in diagnostics {
		for k, v in diagnostic_type {
			diagnostic_array := &merged_diagnostics[k]

			if diagnostic_array == nil {
				merged_diagnostics[k] = make([dynamic]Diagnostic, context.temp_allocator)
				diagnostic_array = &merged_diagnostics[k]
			}

			// cloned, as another thread can free them once this is unlocked
			for diagnostic in v {
				diagnostic := diagnostic
				diagnostic.message = strings.clone(diagnostic.message, context.temp_allocator)
				diagnostic.code = strings.clone(diagnostic.code, context.temp_allocator)
				if diagnostic.tags != nil {
					diagnostic.tags = slice.clone(diagnostic.tags, context.temp_allocator)
				}
				append(diagnostic_array, diagnostic)
			}
		}
	}
	return merged_diagnostics
}

// Publishes the files whose diagnostics changed, and then the `completed` ones even if they did not.
// Clients rely on the latter to tell that a check has finished, and on it being the last to arrive.
push_diagnostics :: proc(writer: ^Writer, completed: []string = nil) {
	if writer == nil {
		return
	}

	sync.guard(&publish_mutex)

	merged_diagnostics := get_merged_diagnostics()

	for uri, list in merged_diagnostics {
		if slice.contains(completed, uri) {
			continue
		}
		published, is_published := published_diagnostics[uri]
		changed := is_published if len(list) == 0 else published != hash_diagnostics(list[:])
		if changed {
			publish_diagnostics(writer, uri, list[:])
		}
	}

	for uri in completed {
		publish_diagnostics(writer, uri, merged_diagnostics[uri][:])
	}
}

// For a client that may have dropped what it was sent, such as when it closed the file
forget_published_diagnostics :: proc(uri: string) {
	sync.guard(&publish_mutex)

	if published, ok := &published_diagnostics[uri]; ok {
		published^ = 0
	}
}

@(private = "file")
publish_diagnostics :: proc(writer: ^Writer, uri: string, list: []Diagnostic) {
	if len(list) == 0 {
		if uri in published_diagnostics {
			key, _ := delete_key(&published_diagnostics, uri)
			delete(key)
		}
	} else if published, ok := &published_diagnostics[uri]; ok {
		published^ = hash_diagnostics(list)
	} else {
		published_diagnostics[strings.clone(uri)] = hash_diagnostics(list)
	}

	notification := Notification {
		jsonrpc = "2.0",
		method  = "textDocument/publishDiagnostics",
		params  = NotificationPublishDiagnosticsParams{uri = uri, diagnostics = list},
	}
	send_notification(notification, writer)
}

@(private = "file")
hash_diagnostics :: proc(list: []Diagnostic) -> u64 {
	h := u64(len(list))
	for &diagnostic in list {
		h = hash.fnv64a(mem.ptr_to_bytes(&diagnostic.range), h)
		h = hash.fnv64a(mem.ptr_to_bytes(&diagnostic.severity), h)
		h = hash.fnv64a(transmute([]u8)diagnostic.code, h)
		h = hash.fnv64a(transmute([]u8)diagnostic.message, h)
		h = hash.fnv64a(slice.to_bytes(diagnostic.tags), h)
	}
	return h
}
