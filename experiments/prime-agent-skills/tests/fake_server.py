"""A local server with the interface of gufo. It answers from a script and keeps the body of every request."""

import json
import threading
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

TOKENS = {"prompt_tokens": 100, "completion_tokens": 10, "total_tokens": 110}


class Cell(str):
    """An answer that calls prime-agent's one tool with this code, after a text if one is given."""

    def __new__(cls, code: str, text: str = ""):
        cell = super().__new__(cls, code)
        cell.text = text
        return cell


class Cut(str):
    """A text that ends because the server's limit of length is reached."""


class Thought(str):
    """An answer that holds only the model's thinking, and no text."""


class CutThought(Thought):
    """Thinking that ends because the server's limit of length is reached."""


class Silence(str):
    """No answer at all. The request stays open."""


class Failure(str):
    """An error 500 with this message, instead of an answer."""


def serve(script: list[str], models: tuple[str, ...] = ()) -> tuple[str, list[dict]]:
    """Start a server that gives one entry of a script to each request: a text or one of the classes above.

    Return its address and the list of requests, which grows. A request after the end of the script is a Failure too.
    When it is asked for its models, it lists these. The server ends with the program.
    """
    requests = []
    lock = threading.Lock()

    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *arguments):
            pass

        def do_GET(self):
            listed = {"object": "list", "data": [{"id": model, "object": "model"} for model in models]}
            self.answer(200, "application/json", json.dumps(listed).encode())

        def do_POST(self):
            body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
            with lock:
                requests.append(body)
                number = len(requests)
            entry = script[number - 1] if number <= len(script) else Failure("the script has ended")
            if isinstance(entry, Silence):
                threading.Event().wait()
            if isinstance(entry, Failure):
                self.answer(500, "application/json", json.dumps({"error": {"message": entry}}).encode())
            else:
                self.answer(200, "text/event-stream", stream(entry, number, body["model"]))

        def answer(self, status, kind, content):
            self.send_response(status)
            self.send_header("Content-Type", kind)
            self.send_header("Content-Length", str(len(content)))
            self.end_headers()
            self.wfile.write(content)

    server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    server.daemon_threads = True
    threading.Thread(target=server.serve_forever, daemon=True).start()
    return f"http://127.0.0.1:{server.server_port}/v1", requests


def stream(entry: str, number: int, model: str) -> bytes:
    """Return an answer in the streaming form of OpenAI's chat completions."""
    delta = {"reasoning_content" if isinstance(entry, Thought) else "content": entry}
    reason = "length" if isinstance(entry, Cut | CutThought) else "stop"
    if isinstance(entry, Cell):
        function = {"name": "python_repl", "arguments": json.dumps({"code": entry})}
        call = {"index": 0, "id": f"call/{number}", "type": "function", "function": function}
        delta = {"content": entry.text or None, "tool_calls": [call]}
        reason = "tool_calls"
    chunks = [
        {"choices": [{"index": 0, "delta": {"role": "assistant", **delta}, "finish_reason": None}]},
        {"choices": [{"index": 0, "delta": {}, "finish_reason": reason}]},
        {"choices": [], "usage": TOKENS},
    ]
    common = {"id": f"answer-{number}", "object": "chat.completion.chunk", "created": 0, "model": model}
    lines = [json.dumps(common | chunk) for chunk in chunks] + ["[DONE]"]
    return "".join(f"data: {line}\n\n" for line in lines).encode()
