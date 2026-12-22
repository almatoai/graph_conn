defmodule GraphConn.WsFrameGcTest do
  use ExUnit.Case, async: false

  alias GraphConn.{MockSockets, TestClient, TestConn}

  setup do
    TestClient.stop()
    on_exit(&TestClient.stop/0)
    :ok
  end

  test "a handler that blocks holds only the decoded message, not the decode's garbage" do
    mock_socket = _start_with_action_ws()
    items = for i <- 1..20_000, do: %{"id" => i, "name" => "item-#{i}", "tags" => ["a", "b"]}
    frame = Jason.encode!(%{type: "block", items: items})

    send(mock_socket, frame)

    assert_receive {:blocked, :"action-ws", msg, frame_pid}, 5_000
    msg_words = :erts_debug.flat_size(msg)
    {:garbage_collection_info, gc} = Process.info(frame_pid, :garbage_collection_info)
    send(frame_pid, :release)

    used_words = gc[:heap_size] + gc[:old_heap_size]

    assert used_words < 1.05 * msg_words,
           "#{used_words} words used for a #{msg_words}-word message"
  end

  test "a handler that blocks does not keep the raw frame alive" do
    mock_socket = _start_with_action_ws()
    frame = Jason.encode!(%{type: "block", data: String.duplicate("a", 1_000_000)})

    send(mock_socket, frame)

    assert_receive {:blocked, :"action-ws", %{"type" => "block"}, frame_pid}, 5_000
    {:binary, binaries} = Process.info(frame_pid, :binary)
    send(frame_pid, :release)

    assert [1_000_000] == for({_id, size, _refc} <- binaries, size >= 1_000_000, do: size)
  end

  defp _start_with_action_ws do
    assert {:ok, _sup_pid} = TestClient.start([])
    assert_receive {:conn_status_changed, :ready}, 15_000

    known_sockets = MockSockets.registered("invoker")
    GraphConn.open_ws_connection(TestConn, :"action-ws")
    assert_receive {:conn_status_changed, :"action-ws", :ready}, 15_000
    deadline = System.monotonic_time(:millisecond) + 5_000
    MockSockets.await_new("invoker", known_sockets, deadline)
  end
end
