"""MCP between assistant-door and what runs in the containers: JSON-RPC 2.0, one message on each line, over the container's input and output.

Both sides can ask the other one something. Requests are handled in a thread of their own, notifications in the order they arrive.
"""
import json
import queue
import threading

LONGEST = 40_000_000  # a message with a picture of a large screen


class Refused(Exception):
    """The other side answered with an error"""


class Gone(Exception):
    """The other side isn't there any more"""


class Link:
    def __init__(self, reader, writer, handle, heard=lambda method, params: None, gone=lambda: None):
        """handle(method, params, cancelled) answers a request, heard(method, params) takes a notification."""
        self.reader, self.writer, self.handle, self.heard, self.gone = reader, writer, handle, heard, gone
        self.writing, self.open = threading.Lock(), True
        self.count, self.waiting, self.working = 0, {}, {}
        threading.Thread(target=self.listen, daemon=True).start()

    def write(self, **message):
        try:
            with self.writing:
                self.writer.write(json.dumps({"jsonrpc": "2.0", **message}) + "\n")
                self.writer.flush()
        except (OSError, ValueError):
            raise Gone

    def notify(self, method, **params):
        self.write(method=method, params=params)

    def start(self, method, params, done):
        """Asks something without waiting. done(result, error) gets the answer, or done(None, None) if the other side vanishes."""
        with self.writing:
            self.count += 1
            number = self.count
            self.waiting[number] = done
        if not self.open:
            self.waiting.pop(number, None)
            raise Gone
        self.write(id=number, method=method, params=params)
        return number

    def cancel(self, number):
        self.notify("notifications/cancelled", requestId=number)

    def request(self, method, check=lambda: None, **params):
        """Asks something and waits. check is called meanwhile, and may raise something to give up."""
        answers = queue.Queue()
        number = self.start(method, params, lambda result, error: answers.put((result, error)))
        try:
            while True:
                check()
                try:
                    result, error = answers.get(timeout=0.05)
                    break
                except queue.Empty:
                    pass
        except BaseException:
            self.waiting.pop(number, None)
            try:
                self.cancel(number)
            except Gone:
                pass
            raise
        if error is not None:
            raise Refused(str(error.get("message"))[:1000] if isinstance(error, dict) else "Unknown error")
        if result is None:
            raise Gone
        return result

    def listen(self):
        try:
            while line := self.reader.readline(LONGEST):
                try:
                    message = json.loads(line)
                    if isinstance(message, dict):
                        self.take(message)
                except (ValueError, RecursionError):
                    pass
        except (OSError, ValueError):
            pass
        self.open = False
        for event in list(self.working.values()):
            event.set()
        for number in list(self.waiting):
            done = self.waiting.pop(number, None)
            if done:
                done(None, None)
        self.gone()

    def take(self, message):
        method, number = message.get("method"), message.get("id")
        params = message.get("params") if isinstance(message.get("params"), dict) else {}
        if isinstance(method, str) and isinstance(number, (int, str)):
            cancelled = self.working[number] = threading.Event()
            threading.Thread(target=self.answer, args=(number, method, params, cancelled), daemon=True).start()
        elif method == "notifications/cancelled":
            event = self.working.get(params.get("requestId")) if isinstance(params.get("requestId"), (int, str)) else None
            if event:
                event.set()
        elif isinstance(method, str):
            self.heard(method, params)
        elif isinstance(number, int):
            done = self.waiting.pop(number, None)
            if done:
                error = message.get("error")
                result = message.get("result")
                done(None if error is not None else result if isinstance(result, dict) else {}, error)

    def answer(self, number, method, params, cancelled):
        try:
            try:
                self.write(id=number, result=self.handle(method, params, cancelled) or {})
            except Refused as problem:
                self.write(id=number, error={"code": -32000, "message": str(problem)})
            except NotImplementedError:
                self.write(id=number, error={"code": -32601, "message": "Unknown method"})
        except Gone:
            pass
        finally:
            self.working.pop(number, None)
