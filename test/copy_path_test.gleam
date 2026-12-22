import gleam/int
import gleam/list
import gleam/string
import gleam/uri
import gleeunit/should
import testcontainer/internal/docker

@external(erlang, "docker_test_server", "with_responses")
fn with_responses(
  responses: List(#(Int, String, Int)),
  body: fn() -> a,
) -> #(a, List(String))

@external(erlang, "testcontainer_test_support", "with_cleanup")
fn with_cleanup(cleanup: fn() -> Nil, body: fn() -> a) -> a

@external(erlang, "file", "write_file")
fn write_file(path: String, content: String) -> a

@external(erlang, "file", "delete")
fn delete_file(path: String) -> a

@external(erlang, "erlang", "unique_integer")
fn unique_integer() -> Int

fn copy(host_suffix: String, container_path: String) {
  let host_path =
    "/tmp/tc_copy_" <> int.to_string(unique_integer()) <> host_suffix
  use <- with_cleanup(fn() {
    delete_file(host_path)
    Nil
  })
  write_file(host_path, "content")
  with_responses([#(200, "", 0)], fn() {
    docker.copy_file_to("owned", host_path, container_path)
  })
}

pub fn copy_reads_non_ascii_host_path_test() {
  let #(outcome, _) = copy("_è_日本.txt", "/tmp/file")
  outcome |> should.equal(Ok(Nil))
}

pub fn copy_preserves_container_directory_test() {
  use directory <- list.each(["/tmp/100%25", "/tmp/a&b=c+d ?#", "/tmp/è/日本"])
  let #(outcome, requests) = copy(".txt", directory <> "/file")
  outcome |> should.equal(Ok(Nil))
  let assert [request] = requests
  let assert [_, target, _] = string.split(request, " ")
  let assert Ok(#(_, query)) = string.split_once(target, "?")
  uri.parse_query(query) |> should.equal(Ok([#("path", directory)]))
}
