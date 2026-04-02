import os
import json
from datetime import datetime, timezone
from urllib.parse import unquote, urlparse

import functions_framework
import requests
from flask import jsonify
from google.cloud import storage
from google.cloud import firestore
from google.cloud import vision

BUCKET_NAME = os.getenv("BUCKET_NAME", "")
CONFIG_FILE = os.getenv("CONFIG_FILE", "urls.json")
OCR_COLLECTION_NAME = os.getenv("COLLECTION_NAME", "ocr_results")
SCREENSHOTS_BUCKET_NAME = os.getenv(
    "SCREENSHOTS_BUCKET_NAME",
    "khomutnyk-anna-22-screenshots-bucket"
)
OCR_MODE = os.getenv("OCR_MODE", "TEXT_DETECTION")

storage_client = storage.Client()
db = firestore.Client()
vision_client = vision.ImageAnnotatorClient()


def load_urls_from_gcs():
    if not BUCKET_NAME:
        raise ValueError("BUCKET_NAME is not set")

    bucket = storage_client.bucket(BUCKET_NAME)
    blob = bucket.blob(CONFIG_FILE)

    if not blob.exists():
        raise FileNotFoundError(
            f"Config file '{CONFIG_FILE}' not found in bucket '{BUCKET_NAME}'"
        )

    content = blob.download_as_text(encoding="utf-8")
    data = json.loads(content)

    urls = data.get("urls", [])
    if not isinstance(urls, list):
        raise ValueError("Field 'urls' must be a list")

    return urls


def check_url(url):
    try:
        response = requests.head(url, timeout=5, allow_redirects=True)
        status = "up" if response.status_code < 400 else "down"

        return {
            "url": url,
            "status": status,
            "http_code": response.status_code,
            "checked_at": datetime.now(timezone.utc).isoformat()
        }

    except requests.RequestException:
        return {
            "url": url,
            "status": "down",
            "http_code": 0,
            "checked_at": datetime.now(timezone.utc).isoformat()
        }


def save_result_to_firestore(result):
    doc_id = (
        result["url"]
        .replace("https://", "")
        .replace("http://", "")
        .replace("/", "_")
    )

    db.collection("monitor_results").document(doc_id).set(result)


def get_all_statuses():
    docs = db.collection("monitor_results").stream()
    results = [doc.to_dict() for doc in docs]
    results.sort(key=lambda x: x.get("url", ""))
    return results


def detect_text_from_gcs(gcs_uri):
    image = vision.Image()
    image.source.image_uri = gcs_uri

    if OCR_MODE == "DOCUMENT_TEXT_DETECTION":
        response = vision_client.document_text_detection(image=image)
        text = response.full_text_annotation.text if response.full_text_annotation else ""
    else:
        response = vision_client.text_detection(image=image)
        text = response.text_annotations[0].description if response.text_annotations else ""

    if response.error.message:
        raise Exception(response.error.message)

    return text


def build_screenshot_gcs_uri(page_url):
    parsed = urlparse(page_url)
    domain = parsed.netloc

    if not domain:
        raise ValueError("Could not extract domain from URL")

    return f"gs://{SCREENSHOTS_BUCKET_NAME}/{domain}/screenshot.png"


def save_ocr_result_to_firestore(result):
    doc_id = (
        result["page_url"]
        .replace("https://", "")
        .replace("http://", "")
        .replace("/", "_")
        .replace(":", "_")
        if result.get("page_url")
        else f"ocr_{datetime.now(timezone.utc).timestamp()}"
    )

    db.collection(OCR_COLLECTION_NAME).document(doc_id).set(result)


def handle_screenshot_ocr(page_url):
    try:
        gcs_uri = build_screenshot_gcs_uri(page_url)
        detected_text = detect_text_from_gcs(gcs_uri)

        result = {
            "page_url": page_url,
            "gcs_uri": gcs_uri,
            "detected_text": detected_text,
            "text_length": len(detected_text),
            "checked_at": datetime.now(timezone.utc).isoformat(),
            "ocr_status": "success"
        }

        try:
            save_ocr_result_to_firestore(result)
            result["saved_to_firestore"] = True
        except Exception as db_error:
            result["saved_to_firestore"] = False
            result["firestore_error"] = str(db_error)

        return result, 200

    except Exception as e:
        return {
            "ocr_status": "failed",
            "saved_to_firestore": False,
            "error": str(e)
        }, 500


@functions_framework.http
def app(request):
    method = request.method.upper()
    path = request.path

    try:
        if method == "GET" and path in ["/", "/monitor/status"]:
            results = get_all_statuses()
            return jsonify(results), 200

        if method == "POST" and path in ["/", "/monitor/status"]:
            urls = load_urls_from_gcs()
            results = []

            for url in urls:
                result = check_url(url)
                save_result_to_firestore(result)
                results.append(result)

            return jsonify({
                "message": "URL check completed successfully",
                "results": results
            }), 200

        if method == "POST" and path.startswith("/monitor/") and path.endswith("/screenshot"):
            encoded_url = path[len("/monitor/"):-len("/screenshot")].strip("/")
            page_url = unquote(encoded_url)

            result, status_code = handle_screenshot_ocr(page_url)
            return jsonify(result), status_code

        return jsonify({
            "error": "Route not found"
        }), 404

    except Exception as e:
        return jsonify({
            "error": str(e)
        }), 500