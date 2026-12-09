import gleam/dict
import gleam/dynamic/decode
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import mochi_upload/multipart.{FormPart}
import mochi_upload/upload
import simplifile

fn temp_dir(name: String) -> String {
  let dir = "build/test_tmp/" <> name
  let _ = simplifile.delete(dir)
  let assert Ok(_) = simplifile.create_directory_all(dir)
  dir
}

fn files_in(dir: String) -> List(String) {
  let assert Ok(names) = simplifile.read_directory(dir)
  names
}

fn operations() {
  FormPart(
    name: "operations",
    filename: None,
    content_type: "application/json",
    content: <<
      "{\"query\":\"mutation($f: Upload) { up(f: $f) }\",\"variables\":{\"f\":null}}",
    >>,
  )
}

fn map(json: String) {
  FormPart(
    name: "map",
    filename: None,
    content_type: "application/json",
    content: <<json:utf8>>,
  )
}

fn file(name: String, mime: String) {
  FormPart(
    name: name,
    filename: Some(name <> ".txt"),
    content_type: mime,
    content: <<"hello">>,
  )
}

pub fn mapped_file_is_written_test() {
  let dir = temp_dir("mapped")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  let assert Ok(request) =
    multipart.parse_multipart_request(
      [operations(), map("{\"0\":[\"variables.f\"]}"), file("0", "text/plain")],
      config,
    )
  let assert Ok(uploaded) = dict.get(request.files, "0")
  simplifile.read(uploaded.path) |> should.equal(Ok("hello"))
  list.length(files_in(dir)) |> should.equal(1)
}

pub fn unmapped_file_is_not_written_test() {
  let dir = temp_dir("unmapped")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  let assert Ok(request) =
    multipart.parse_multipart_request(
      [
        operations(),
        map("{\"0\":[\"variables.f\"]}"),
        file("0", "text/plain"),
        file("extra", "text/plain"),
      ],
      config,
    )
  dict.has_key(request.files, "extra") |> should.be_false
  list.length(files_in(dir)) |> should.equal(1)
}

pub fn rejected_request_leaves_no_files_test() {
  let dir = temp_dir("rejected")
  let config =
    multipart.default_config()
    |> multipart.with_temp_directory(dir)
    |> multipart.with_allowed_mime_types(["text/plain"])
  multipart.parse_multipart_request(
    [
      operations(),
      map("{\"0\":[\"variables.f\"],\"1\":[\"variables.g\"]}"),
      file("0", "text/plain"),
      file("1", "application/x-sh"),
    ],
    config,
  )
  |> should.be_error
  files_in(dir) |> should.equal([])
}

pub fn failed_write_removes_earlier_files_test() {
  let dir = temp_dir("failed_write")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  let bad =
    FormPart(
      name: "1",
      filename: Some("bad\u{0000}name"),
      content_type: "text/plain",
      content: <<"x">>,
    )
  multipart.parse_multipart_request(
    [
      operations(),
      map("{\"0\":[\"variables.f\"],\"1\":[\"variables.g\"]}"),
      file("0", "text/plain"),
      bad,
    ],
    config,
  )
  |> should.be_error
  files_in(dir) |> should.equal([])
}

fn ops(json: String) {
  FormPart(
    name: "operations",
    filename: None,
    content_type: "application/json",
    content: <<json:utf8>>,
  )
}

pub fn file_goes_into_list_slot_test() {
  let dir = temp_dir("list_slot")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  let assert Ok(request) =
    multipart.parse_multipart_request(
      [
        ops(
          "{\"query\":\"mutation($fs: [Upload]) { up(fs: $fs) }\",\"variables\":{\"fs\":[null,null]}}",
        ),
        map("{\"0\":[\"variables.fs.0\"],\"1\":[\"variables.fs.1\"]}"),
        file("0", "text/plain"),
        file("1", "text/plain"),
      ],
      config,
    )
  let assert multipart.SingleOperation(variables: vars, ..) = request.operations
  let assert Ok(fs) = dict.get(vars, "fs")
  let assert Ok([a, b]) = decode.run(fs, decode.list(decode.dynamic))
  upload.from_dynamic(a) |> should.be_ok
  upload.from_dynamic(b) |> should.be_ok
}

pub fn path_to_non_null_value_is_rejected_and_cleaned_up_test() {
  let dir = temp_dir("non_null")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  multipart.parse_multipart_request(
    [
      ops(
        "{\"query\":\"mutation($f: Upload) { up(f: $f) }\",\"variables\":{\"f\":\"keep\"}}",
      ),
      map("{\"0\":[\"variables.f\"]}"),
      file("0", "text/plain"),
    ],
    config,
  )
  |> should.be_error
  files_in(dir) |> should.equal([])
}

pub fn path_to_undeclared_variable_is_rejected_test() {
  let dir = temp_dir("undeclared")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  multipart.parse_multipart_request(
    [
      operations(),
      map("{\"0\":[\"variables.other\"]}"),
      file("0", "text/plain"),
    ],
    config,
  )
  |> should.be_error
}

pub fn invalid_batch_operation_is_rejected_test() {
  let dir = temp_dir("batch_invalid")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  multipart.parse_multipart_request(
    [
      ops(
        "[{\"nope\":1},{\"query\":\"mutation($f: Upload) { up(f: $f) }\",\"variables\":{\"f\":null}}]",
      ),
      map("{\"0\":[\"1.variables.f\"]}"),
      file("0", "text/plain"),
    ],
    config,
  )
  |> should.be_error
  files_in(dir) |> should.equal([])
}

pub fn batch_files_reach_their_operation_test() {
  let dir = temp_dir("batch_ok")
  let config = multipart.default_config() |> multipart.with_temp_directory(dir)
  let query = "\"query\":\"mutation($f: Upload) { up(f: $f) }\""
  let assert Ok(request) =
    multipart.parse_multipart_request(
      [
        ops(
          "[{"
          <> query
          <> ",\"variables\":{\"f\":null}},{"
          <> query
          <> ",\"variables\":{\"f\":null}}]",
        ),
        map("{\"a\":[\"1.variables.f\"]}"),
        file("a", "text/plain"),
      ],
      config,
    )
  let assert multipart.BatchOperations([first, second]) = request.operations
  let assert Ok(f0) = dict.get(first.variables, "f")
  let assert Ok(f1) = dict.get(second.variables, "f")
  upload.from_dynamic(f0) |> should.be_error
  let assert Ok(uploaded) = upload.from_dynamic(f1)
  uploaded.filename |> should.equal("a.txt")
}
