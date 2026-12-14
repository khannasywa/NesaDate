<!DOCTYPE html>
<html lang="id">
<head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>Reset Password NesaDate</title>
    <style>
        body { font-family: system-ui, -apple-system, sans-serif; margin: 0; background: #f5f8fe; color: #19365d; }
        main { max-width: 520px; margin: 10vh auto; padding: 28px; background: #fff; border-radius: 16px; box-shadow: 0 8px 30px rgba(0,55,112,.08); }
        h1 { font-size: 20px; margin-top: 0; }
        code { display: block; word-break: break-all; background: #eef4fc; padding: 12px; border-radius: 10px; margin: 8px 0 16px; }
        ol { line-height: 1.7; padding-left: 20px; }
    </style>
</head>
<body>
<main>
    <h1>Reset Password NesaDate</h1>
    <p>Buka aplikasi NesaDate, ketuk <strong>Lupa password?</strong> di layar login, lalu masukkan email dan token berikut:</p>
    @if ($email)
        <p>Email akun:</p>
        <code>{{ $email }}</code>
    @endif
    <p>Token reset (berlaku 60 menit):</p>
    <code>{{ $token }}</code>
    <ol>
        <li>Masukkan email akun kamu.</li>
        <li>Tempel token di atas.</li>
        <li>Tentukan password baru (minimal 8 karakter).</li>
    </ol>
    <p>Setelah berhasil, semua sesi lama dicabut — silakan login kembali.</p>
</main>
</body>
</html>
