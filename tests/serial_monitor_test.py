"""Exercise the serial monitor with separate terminal and device PTYs."""

import os
import pty
import select
import signal
import subprocess
import sys
import termios
import time
import unittest
from pathlib import Path

MONITOR = Path(__file__).resolve().parents[1] / "bin/nvim-serial-monitor"


def read_until(fd, text):
    result = b""
    deadline = time.monotonic() + 5
    while text not in result:
        remaining = deadline - time.monotonic()
        if remaining <= 0 or not select.select([fd], [], [], remaining)[0]:
            raise AssertionError(f"Missing {text!r} in {result!r}")
        result += os.read(fd, 4096)
    return result


class SerialMonitorTest(unittest.TestCase):
    def setUp(self):
        self.console, self.console_slave = pty.openpty()
        self.device, self.device_slave = pty.openpty()
        self.device_name = os.ttyname(self.device_slave)
        self.console_settings = termios.tcgetattr(self.console_slave)
        self.device_settings = termios.tcgetattr(self.device_slave)
        self.process = subprocess.Popen(
            [sys.executable, str(MONITOR)],
            stdin=self.console_slave, stdout=self.console_slave, stderr=self.console_slave,
        )

    def tearDown(self):
        if self.process.poll() is None:
            self.process.kill()
        self.process.wait(timeout=5)
        for fd in (self.console, self.console_slave, self.device, self.device_slave):
            os.close(fd)

    def test_bidirectional_and_disconnect_restores_settings(self):
        read_until(self.console, b"Port number")
        os.write(self.console, (self.device_name + "\n").encode())
        read_until(self.console, b"Baud rate")
        os.write(self.console, b"\n")
        read_until(self.console, b"Ctrl-X")
        self.assertEqual(termios.tcgetattr(self.device_slave)[4], termios.B115200)
        os.write(self.console, b"hello")
        self.assertIn(b"hello", read_until(self.device, b"hello"))
        os.write(self.device, b"world\r\n")
        self.assertIn(b"world\r\n", read_until(self.console, b"world\r\n"))
        os.write(self.console, b"\x18")
        self.assertEqual(self.process.wait(timeout=5), 0)
        self.assertEqual(termios.tcgetattr(self.console_slave), self.console_settings)
        self.assertEqual(termios.tcgetattr(self.device_slave), self.device_settings)

    def test_cancel_does_not_open_device(self):
        read_until(self.console, b"Port number")
        os.write(self.console, b"\n")
        self.assertEqual(self.process.wait(timeout=5), 0)
        self.assertEqual(termios.tcgetattr(self.device_slave), self.device_settings)

    def test_invalid_baud_does_not_open_device(self):
        read_until(self.console, b"Port number")
        os.write(self.console, (self.device_name + "\n").encode())
        read_until(self.console, b"Baud rate")
        os.write(self.console, b"not-a-rate\n")
        read_until(self.console, b"Unsupported baud rate")
        self.assertEqual(self.process.wait(timeout=5), 1)
        self.assertEqual(termios.tcgetattr(self.device_slave), self.device_settings)

    def test_missing_port_returns_to_selection(self):
        read_until(self.console, b"Port number")
        os.write(self.console, b"/dev/does-not-exist-nvim-test\n")
        read_until(self.console, b"Baud rate")
        os.write(self.console, b"\n")
        self.assertIn(b"No such file or directory", read_until(self.console, b"Port number"))
        os.write(self.console, (self.device_name + "\n").encode())
        read_until(self.console, b"Baud rate")
        os.write(self.console, b"\n")
        read_until(self.console, b"Ctrl-X")
        os.write(self.console, b"\x18")
        self.assertEqual(self.process.wait(timeout=5), 0)

    def test_termination_restores_settings(self):
        read_until(self.console, b"Port number")
        os.write(self.console, (self.device_name + "\n").encode())
        read_until(self.console, b"Baud rate")
        os.write(self.console, b"9600\n")
        read_until(self.console, b"Ctrl-X")
        self.assertEqual(termios.tcgetattr(self.device_slave)[4], termios.B9600)
        self.process.send_signal(signal.SIGTERM)
        self.assertEqual(self.process.wait(timeout=5), 128 + signal.SIGTERM)
        self.assertEqual(termios.tcgetattr(self.console_slave), self.console_settings)
        self.assertEqual(termios.tcgetattr(self.device_slave), self.device_settings)


if __name__ == "__main__":
    unittest.main()
