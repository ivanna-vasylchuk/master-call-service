"""Адаптер файлового сховища [boto3]: тимчасові посилання (pre-signed URL) на фото й документи.

Телефон завантажує файл напряму в S3-сумісне сховище, не через API (АЗВ-1).
"""
import uuid

from app.config import settings


class FileStorageAdapter:
    def __init__(self):
        self.enabled = bool(settings.s3_endpoint_url and settings.s3_access_key)
        self._public = None

    def _client(self, public: bool = True):
        import boto3
        from botocore.config import Config
        endpoint = (settings.s3_public_endpoint_url or settings.s3_endpoint_url) if public else settings.s3_endpoint_url
        return boto3.client(
            "s3", endpoint_url=endpoint, aws_access_key_id=settings.s3_access_key,
            aws_secret_access_key=settings.s3_secret_key, region_name=settings.s3_region,
            config=Config(signature_version="s3v4", s3={"addressing_style": "path"}),
        )

    def ensure_bucket(self) -> None:
        if not self.enabled:
            return
        c = self._client(public=False)
        try:
            c.head_bucket(Bucket=settings.s3_bucket)
        except Exception:
            c.create_bucket(Bucket=settings.s3_bucket)
        try:
            c.put_bucket_cors(Bucket=settings.s3_bucket, CORSConfiguration={"CORSRules": [{
                "AllowedOrigins": ["*"], "AllowedMethods": ["GET", "PUT"], "AllowedHeaders": ["*"]}]})
        except Exception:
            pass  # не всі сховища дозволяють налаштувати CORS через API

    def new_key(self, folder: str, filename: str) -> str:
        ext = filename.rsplit(".", 1)[-1].lower() if "." in filename else "bin"
        return f"{folder}/{uuid.uuid4().hex}.{ext}"

    def upload_url(self, key: str, content_type: str) -> str:
        if not self.enabled:
            return f"{settings.public_api_url}/api/files/local-upload/{key}"
        return self._client().generate_presigned_url(
            "put_object", Params={"Bucket": settings.s3_bucket, "Key": key, "ContentType": content_type},
            ExpiresIn=900)

    def download_url(self, key: str) -> str:
        if not self.enabled:
            return f"{settings.public_api_url}/api/files/local/{key}"
        return self._client().generate_presigned_url(
            "get_object", Params={"Bucket": settings.s3_bucket, "Key": key}, ExpiresIn=3600)
