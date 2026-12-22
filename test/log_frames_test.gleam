import gleam/bit_array
import gleam/list
import gleeunit/should

@external(erlang, "docker_transport", "strip_log_frames")
fn strip_log_frames(data: BitArray) -> BitArray

fn frame(stream: Int, data: BitArray) -> BitArray {
  <<stream, 0:24, { bit_array.byte_size(data) }:32, data:bits>>
}

pub fn strips_interleaved_streams_in_order_test() {
  [frame(1, <<"out ":utf8>>), frame(2, <<>>), frame(2, <<"err":utf8>>)]
  |> bit_array.concat
  |> strip_log_frames
  |> should.equal(<<"out err":utf8>>)
}

pub fn keeps_unframed_and_truncated_data_test() {
  strip_log_frames(<<"plain":utf8>>) |> should.equal(<<"plain":utf8>>)
  strip_log_frames(<<frame(1, <<"a":utf8>>):bits, 1, 0:24, 9:32, "cut":utf8>>)
  |> should.equal(<<"acut":utf8>>)
}

// Quadratic copying makes this input exceed the runner's test timeout.
pub fn strips_large_logs_test() {
  let line = bit_array.concat(list.repeat(<<"0123456789":utf8>>, 10))
  let lines = list.repeat(line, 100_000)
  let stripped =
    lines
    |> list.map(frame(1, _))
    |> bit_array.concat
    |> strip_log_frames
  { stripped == bit_array.concat(lines) } |> should.be_true()
}
