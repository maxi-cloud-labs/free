<?php
// The JSON of receive-email on stdin, handled by the kernel as POST /api/email with the key of .env.local
use App\Kernel;
use Symfony\Component\Dotenv\Dotenv;
use Symfony\Component\HttpFoundation\Request;

if (PHP_SAPI !== "cli")
	exit(64);
require dirname(__DIR__) . "/vendor/autoload.php";
(new Dotenv())->bootEnv(dirname(__DIR__) . "/.env");
$kernel = new Kernel($_SERVER["APP_ENV"], (bool) $_SERVER["APP_DEBUG"]);
$request = Request::create("/api/email", "POST", [], [], [], [
	"CONTENT_TYPE" => "application/json",
	"HTTP_ACCEPT" => "application/json",
	"HTTP_AUTHORIZATION" => $_SERVER["CREATE_RECEIVED_EMAIL_API_AUTHORIZATION_KEY"] ?? "",
	"REMOTE_ADDR" => "127.0.0.1",
], stream_get_contents(STDIN));
$response = $kernel->handle($request);
$kernel->terminate($request, $response);
$status = $response->getStatusCode();
if ($status !== 201)
	echo $status . " " . $response->getContent() . "\n";
// 422: the DTO refused the message (bounce); anything else: postfix retries later
exit($status === 201 ? 0 : ($status === 422 ? 67 : 75));
