import gleam/dict
import gleam/list
import gleam/option.{None, Some}
import gleeunit/should
import mochi_upload/multipart.{FormPart}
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
