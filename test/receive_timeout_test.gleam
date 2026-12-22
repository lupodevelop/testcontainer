import gleeunit/should
import testcontainer/internal/docker.{Infinity, Milliseconds}

@external(erlang, "docker_test_server", "with_responses")
fn with_responses(
  responses: List(#(Int, String, Int)),
  body: fn() -> a,
) -> #(a, List(String))

@external(erlang, "docker_transport", "request")
fn request(
  method: String,
  path: String,
  headers: List(#(String, String)),
  body: String,
  timeout: docker.ReceiveTimeout,
) -> Result(#(Int, String), String)

fn slow_request(timeout: docker.ReceiveTimeout) {
  let #(outcome, _) =
    with_responses([#(200, "done", 200)], fn() {
      request("GET", "/slow", [], "", timeout)
    })
  outcome
}

pub fn request_honours_receive_timeout_test() {
  slow_request(Milliseconds(20)) |> should.be_error()
  slow_request(Milliseconds(5000)) |> should.equal(Ok(#(200, "done")))
  slow_request(Infinity) |> should.equal(Ok(#(200, "done")))
}

pub fn stop_waits_longer_than_the_grace_period_test() {
  let assert Milliseconds(short) = docker.stop_receive_timeout(0)
  let assert Milliseconds(long) = docker.stop_receive_timeout(60)
  { short > 0 } |> should.be_true()
  { long - short } |> should.equal(60_000)
}

pub fn negative_stop_timeout_waits_indefinitely_test() {
  docker.stop_receive_timeout(-1) |> should.equal(Infinity)
}
