import os
import sys
from pathlib import Path

# Ensure workspace root is on sys.path whether executed as module or script
ROOT_DIR = Path(__file__).resolve().parent.parent
if str(ROOT_DIR) not in sys.path:
    sys.path.insert(0, str(ROOT_DIR))

from backend.app import create_app
from backend.extensions import socketio

app = create_app()

if __name__ == "__main__":
    host = os.getenv("FLASK_HOST", "127.0.0.1")
    port = int(os.getenv("FLASK_PORT", "5000"))
    debug = os.getenv("FLASK_ENV", "development") == "development"
    socketio.run(app, host=host, port=port, debug=debug, allow_unsafe_werkzeug=True)
