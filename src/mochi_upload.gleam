//// File upload support for mochi GraphQL.
////
//// Implements the GraphQL multipart request specification.
////
//// ## Usage
////
//// This package does not parse the HTTP body. Split it into
//// `multipart.FormPart`s with your server's multipart parser, and cap the
//// body size there: `max_file_size` is checked after the parts are in memory.
////
//// ```gleam
//// import mochi_upload/multipart
////
//// let config =
////   multipart.default_config()
////   |> multipart.with_max_file_size(10 * 1024 * 1024)
////
//// case multipart.parse_multipart_request(form_parts, config) {
////   Ok(request) -> execute_with_uploads(request)
////   Error(e) -> handle_error(multipart.format_error(e))
//// }
//// ```

import mochi/schema.{type ScalarType}
import mochi_upload/upload.{type UploadConfig, type UploadedFile}

pub fn default_config() -> UploadConfig {
  upload.default_config()
}

pub fn with_max_file_size(config: UploadConfig, size: Int) -> UploadConfig {
  upload.with_max_file_size(config, size)
}

pub fn with_max_files(config: UploadConfig, count: Int) -> UploadConfig {
  upload.with_max_files(config, count)
}

pub fn with_allowed_mime_types(
  config: UploadConfig,
  types: List(String),
) -> UploadConfig {
  upload.with_allowed_mime_types(config, types)
}

pub fn allow_images(config: UploadConfig) -> UploadConfig {
  upload.allow_images(config)
}

pub fn allow_documents(config: UploadConfig) -> UploadConfig {
  upload.allow_documents(config)
}

pub fn upload_scalar() -> ScalarType {
  upload.upload_scalar()
}

pub fn read_string(file: UploadedFile) -> Result(String, upload.UploadError) {
  upload.read_string(file)
}

pub fn cleanup(file: UploadedFile) -> Result(Nil, upload.UploadError) {
  upload.cleanup(file)
}
