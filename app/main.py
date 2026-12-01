import logging
import os

from flask import Flask, jsonify

app = Flask(__name__)
logging.basicConfig(level=logging.INFO)
log = logging.getLogger("orders-service")

ORDERS = [
    {"id": 1001, "item": "SMS bundle 10k", "status": "shipped"},
    {"id": 1002, "item": "WhatsApp template pack", "status": "processing"},
    {"id": 1003, "item": "Voice minutes 5k", "status": "pending"},
]


@app.route("/health")
def health():
    return jsonify(status="ok"), 200


@app.route("/orders")
def orders():
    log.info("orders requested count=%d", len(ORDERS))
    return jsonify(orders=ORDERS), 200


if __name__ == "__main__":
    port = int(os.environ.get("PORT", "5000"))
    app.run(host="127.0.0.1", port=port, debug=True)
