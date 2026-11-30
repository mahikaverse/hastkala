"""SMTP email delivery for OTP auth flows."""

import logging
import smtplib
import ssl
from email.mime.multipart import MIMEMultipart
from email.mime.text import MIMEText
from typing import Optional

from app.core.config import settings
from app.services.email_templates import otp_email_template

logger = logging.getLogger("rackai.email")


class EmailSendError(Exception):
    pass


def smtp_configured() -> bool:
    return bool(settings.SMTP_HOST and settings.SMTP_USERNAME and settings.SMTP_PASSWORD)


def send_otp_email(
    to_email: str,
    purpose: str,
    otp: str,
    name: str = "",
) -> None:
    """Send an OTP / notification email. Raises EmailSendError on failure."""
    subject, html = otp_email_template(
        purpose=purpose,
        otp=otp,
        name=name,
        expiry_minutes=settings.OTP_EXPIRY_MINUTES,
    )
    send_mail(to_email=to_email, subject=subject, html_body=html)


def send_mail(to_email: str, subject: str, html_body: str, text_body: Optional[str] = None) -> None:
    if not smtp_configured():
        raise EmailSendError("SMTP is not configured")

    msg = MIMEMultipart("alternative")
    msg["Subject"] = subject
    msg["From"] = f"{settings.SMTP_FROM_NAME} <{settings.SMTP_FROM_EMAIL}>"
    msg["To"] = to_email

    if text_body:
        msg.attach(MIMEText(text_body, "plain", "utf-8"))
    msg.attach(MIMEText(html_body, "html", "utf-8"))

    host = settings.SMTP_HOST
    port = settings.SMTP_PORT
    username = settings.SMTP_USERNAME
    password = settings.SMTP_PASSWORD
    use_ssl = settings.SMTP_USE_SSL
    use_tls = settings.SMTP_USE_TLS

    try:
        if use_ssl:
            context = ssl.create_default_context()
            with smtplib.SMTP_SSL(host, port, context=context, timeout=20) as server:
                server.login(username, password)
                server.sendmail(settings.SMTP_FROM_EMAIL, [to_email], msg.as_string())
        else:
            with smtplib.SMTP(host, port, timeout=20) as server:
                if use_tls:
                    server.starttls(context=ssl.create_default_context())
                server.login(username, password)
                server.sendmail(settings.SMTP_FROM_EMAIL, [to_email], msg.as_string())
        logger.info("Email sent to %s (subject=%s)", to_email, subject)
    except smtplib.SMTPAuthenticationError as e:
        logger.error("SMTP auth failed: %s", e)
        raise EmailSendError("SMTP authentication failed") from e
    except Exception as e:
        logger.error("SMTP send failed: %s", e)
        raise EmailSendError(f"Could not send email: {e}") from e
