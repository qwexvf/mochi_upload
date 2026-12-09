-module(mochi_upload_ffi).
-export([to_uploaded_file/1]).

to_uploaded_file({uploaded_file, Filename, MimeType, Path, Size} = File)
  when is_binary(Filename), is_binary(MimeType), is_binary(Path),
       is_integer(Size) ->
    {ok, File};
to_uploaded_file(_) ->
    {error, nil}.
