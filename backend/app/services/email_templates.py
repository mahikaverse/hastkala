"""Reusable HTML email templates for RackAI auth flows."""

from html import escape


def _shell(title: str, body_html: str, footer: str = "RackAI — Handcrafted with love") -> str:
    return f"""<!DOCTYPE html>
<html>
<head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"></head>
<body style="margin:0;padding:0;background:#f6f1e8;font-family:Segoe UI,Roboto,Helvetica,Arial,sans-serif;">
  <table role="presentation" width="100%" cellpadding="0" cellspacing="0" style="background:#f6f1e8;padding:24px 0;">
    <tr><td align="center">
      <table role="presentation" width="560" cellpadding="0" cellspacing="0" style="max-width:560px;width:100%;background:#ffffff;border-radius:16px;overflow:hidden;box-shadow:0 4px 18px rgba(0,0,0,0.06);">
        <tr>
          <td style="background:#c45c26;padding:28px 32px;">
            <div style="color:#fff;font-size:22px;font-weight:700;letter-spacing:0.5px;">RackAI</div>
            <div style="color:#ffe8d6;font-size:13px;margin-top:4px;">{escape(title)}</div>
          </td>
        </tr>
        <tr>
          <td style="padding:32px;">
            {body_html}
          </td>
        </tr>
        <tr>
          <td style="padding:16px 32px 28px;border-top:1px solid #eee9e0;">
            <div style="color:#8a8078;font-size:12px;">{escape(footer)}</div>
          </td>
        </tr>
      </table>
    </td></tr>
  </table>
</body>
</html>"""


def otp_email_template(
    purpose: str,
    otp: str,
    name: str = "",
    expiry_minutes: int = 5,
) -> tuple[str, str]:
    """Returns (subject, html_body)."""
    safe_name = escape(name or "")
    greeting = f"Hi {safe_name}," if safe_name else "Hi there,"

    if purpose == "password_reset":
        subject = "Reset your RackAI password"
        heading = "Password reset code"
        intro = (
            "We received a request to reset the password for your RackAI account. "
            "Use the code below to choose a new password."
        )
        cta = "If you didn't request this, you can safely ignore this email."
    elif purpose == "password_changed":
        subject = "Your RackAI password was changed"
        heading = "Password updated"
        intro = (
            "Your RackAI password has been successfully changed. "
            "If this wasn't you, reset your password immediately."
        )
        cta = ""
    else:  # email_verification
        subject = "Verify your RackAI email"
        heading = "Verify your email"
        intro = (
            "Welcome to RackAI! Enter the code below to verify your email "
            "and activate your account."
        )
        cta = "This code expires in a few minutes — don't share it with anyone."

    if purpose == "password_changed":
        body = f"""
        <p style="font-size:15px;color:#3d3630;margin:0 0 16px;">{greeting}</p>
        <p style="font-size:15px;color:#3d3630;margin:0 0 8px;">{intro}</p>
        """
        return subject, _shell(heading, body)

    body = f"""
    <p style="font-size:15px;color:#3d3630;margin:0 0 16px;">{greeting}</p>
    <p style="font-size:15px;color:#3d3630;margin:0 0 20px;">{intro}</p>
    <div style="text-align:center;margin:28px 0;">
      <div style="display:inline-block;background:#fdf6ef;border:2px dashed #c45c26;border-radius:12px;padding:18px 36px;">
        <div style="font-size:36px;font-weight:700;letter-spacing:10px;color:#c45c26;font-family:Consolas,Menlo,monospace;">
          {escape(otp)}
        </div>
      </div>
    </div>
    <p style="font-size:13px;color:#8a8078;text-align:center;margin:0 0 8px;">
      Expires in {expiry_minutes} minutes
    </p>
    <p style="font-size:13px;color:#8a8078;text-align:center;margin:0;">{escape(cta)}</p>
    """
    return subject, _shell(heading, body)
