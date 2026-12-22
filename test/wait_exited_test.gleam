import gleam/list
import gleam/string
import gleeunit/should
import testcontainer/error
import testcontainer/internal/wait_runner
import testcontainer/wait

@external(erlang, "docker_test_server", "with_responses")
fn with_responses(
  responses: List(#(Int, String, Int)),
  body: fn() -> a,
) -> #(a, List(String))

@external(erlang, "docker_transport", "now_ms")
fn now_ms() -> Int

fn inspect(status: String) -> #(Int, String, Int) {
  #(
    200,
    "{\"State\":{\"Status\":\""
      <> status
      <> "\",\"ExitCode\":37},\"NetworkSettings\":{\"Ports\":{}}}",
    0,
  )
}

fn wait_for_log(responses: List(#(Int, String, Int))) {
  with_responses(responses, fn() {
    wait_runner.run(
      wait.log("ready")
        |> wait.with_timeout(2000)
        |> wait.with_poll_interval(10),
      "owned",
      "127.0.0.1",
    )
  })
}

pub fn wait_stops_when_container_has_exited_test() {
  use status <- list.each(["exited", "dead"])
  let #(outcome, requests) =
    wait_for_log([inspect(status), #(200, "crashed", 0)])
  case outcome {
    Error(error.WaitFailed(_, reason)) ->
      string.contains(reason, "37") |> should.be_true()
    other -> panic as { "unexpected outcome: " <> string.inspect(other) }
  }
  list.length(requests) |> should.equal(2)
}

pub fn wait_accepts_exited_container_that_satisfies_strategy_test() {
  let #(outcome, _) = wait_for_log([inspect("exited"), #(200, "ready", 0)])
  outcome |> should.equal(Ok(Nil))
}

pub fn wait_keeps_polling_running_container_test() {
  let #(outcome, _) =
    wait_for_log([
      inspect("running"),
      #(200, "", 0),
      inspect("running"),
      #(200, "ready", 0),
    ])
  outcome |> should.equal(Ok(Nil))
}

pub fn default_poll_interval_retries_promptly_test() {
  let #(#(outcome, elapsed), _) =
    with_responses(
      [
        inspect("running"),
        #(200, "", 0),
        inspect("running"),
        #(200, "ready", 0),
      ],
      fn() {
        let start = now_ms()
        let outcome = wait_runner.run(wait.log("ready"), "owned", "127.0.0.1")
        #(outcome, now_ms() - start)
      },
    )
  outcome |> should.equal(Ok(Nil))
  { elapsed < 800 } |> should.be_true()
}
