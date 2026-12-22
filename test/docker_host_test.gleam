import gleam/list
import gleam/string
import gleeunit/should
import testcontainer/error
import testcontainer/internal/docker

@external(erlang, "docker_test_server", "with_responses")
fn with_responses(
  responses: List(#(Int, String, Int)),
  body: fn() -> a,
) -> #(a, List(String))

@external(erlang, "testcontainer_test_support", "with_env")
fn with_env(name: String, value: String, body: fn() -> a) -> a

@external(erlang, "docker_transport", "endpoint_label")
fn endpoint_label() -> String

@external(erlang, "os", "getenv")
fn getenv(name: List(Int)) -> List(Int)

fn docker_host() -> String {
  "DOCKER_HOST"
  |> string.to_utf_codepoints
  |> list.map(string.utf_codepoint_to_int)
  |> getenv
  |> list.filter_map(string.utf_codepoint)
  |> string.from_utf_codepoints
}

pub fn unsupported_docker_host_is_reported_test() {
  use host <- list.each([
    "ssh://me@remote",
    "http://remote:2375",
    "remote:2375",
    "unix://",
    "tcp://",
    "tcp://remote:port",
    "tcp://remote:0",
    "tcp://remote:65536",
    "tcp://remote:2375/prefix",
    "tcp://remote:2375?query",
    "tcp://me@remote:2375",
    "tcp://::1:2375",
  ])
  case with_env("DOCKER_HOST", host, docker.ping) {
    Error(error.DockerUnavailable(endpoint, reason)) -> {
      endpoint |> should.equal(host)
      string.contains(reason, "unsupported_docker_host") |> should.be_true()
    }
    other -> panic as { host <> " gave " <> string.inspect(other) }
  }
}

pub fn tcp_docker_host_accepts_trailing_slash_test() {
  let #(outcome, requests) =
    with_responses([#(200, "OK", 0)], fn() {
      with_env("DOCKER_HOST", docker_host() <> "/", docker.ping)
    })
  outcome |> should.equal(Ok(Nil))
  list.length(requests) |> should.equal(1)
}

pub fn tcp_docker_host_accepts_ipv6_test() {
  with_env("DOCKER_HOST", "tcp://[::1]:1234", endpoint_label)
  |> should.equal("[::1]:1234")
}

pub fn tcp_docker_host_defaults_port_test() {
  with_env("DOCKER_HOST", "tcp://remote", endpoint_label)
  |> should.equal("remote:2375")
}
