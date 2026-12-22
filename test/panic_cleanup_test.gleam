import gleam/list
import gleam/string
import gleeunit/should
import testcontainer
import testcontainer/container
import testcontainer/error
import testcontainer/formula

@external(erlang, "docker_test_server", "with_responses")
fn with_responses(
  responses: List(#(Int, String, Int)),
  body: fn() -> a,
) -> #(a, List(String))

@external(erlang, "testcontainer_test_support", "catch_exception")
fn catch_exception(body: fn() -> a) -> Result(a, String)

const inspect = "{\"NetworkSettings\":{\"Ports\":{}}}"

pub fn with_container_removes_container_when_body_panics_test() {
  assert_container_removed(fn() {
    testcontainer.with_container(container.new("image"), fn(_) {
      panic as "body failure"
    })
  })
}

pub fn with_container_mapped_removes_container_when_body_panics_test() {
  assert_container_removed(fn() {
    testcontainer.with_container_mapped(
      container.new("image"),
      fn(e: error.Error) { e },
      fn(_) { panic as "body failure" },
    )
  })
}

pub fn with_formula_removes_container_when_extract_panics_test() {
  assert_container_removed(fn() {
    formula.new(container.new("image"), fn(_) { panic as "body failure" })
    |> testcontainer.with_formula(fn(_) { Ok(Nil) })
  })
}

pub fn with_network_removes_network_when_body_panics_test() {
  let #(outcome, requests) =
    with_responses([#(201, "{\"Id\":\"owned\"}", 0), #(204, "", 0)], fn() {
      catch_exception(fn() {
        testcontainer.with_network("net", fn(_) { panic as "body failure" })
      })
    })
  assert_body_failure(outcome)
  list.count(requests, string.starts_with(_, "DELETE /networks/owned "))
  |> should.equal(1)
}

pub fn cleanup_failure_does_not_mask_body_panic_test() {
  let #(outcome, _) =
    with_responses([#(201, "{\"Id\":\"owned\"}", 0), #(500, "no", 0)], fn() {
      catch_exception(fn() {
        testcontainer.with_network("net", fn(_) { panic as "body failure" })
      })
    })
  assert_body_failure(outcome)
}

fn assert_container_removed(run: fn() -> Result(Nil, error.Error)) {
  let #(outcome, requests) =
    with_responses(
      [
        #(200, "OK", 0),
        #(200, "{}", 0),
        #(201, "{\"Id\":\"owned\"}", 0),
        #(204, "", 0),
        #(200, inspect, 0),
        #(200, inspect, 0),
        #(204, "", 0),
        #(204, "", 0),
      ],
      fn() { catch_exception(run) },
    )
  assert_body_failure(outcome)
  list.count(requests, string.starts_with(_, "DELETE /containers/owned?"))
  |> should.equal(1)
}

fn assert_body_failure(outcome: Result(a, String)) {
  case outcome {
    Error(reason) -> string.contains(reason, "body failure") |> should.be_true()
    Ok(_) -> panic as "expected the body's panic to propagate"
  }
}
