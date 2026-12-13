#include <stdlib.h>
#include <stdio.h>
#include <time.h>
#include <string.h>
#include <sys/stat.h>
#include <security/pam_modules.h>
#include <security/pam_ext.h>
#include <curl/curl.h>
#include <curl/easy.h>
#include "cJSON.h"
#include "macro.h"

//Functions
// userdata is a 1024-byte buffer: keep room for the terminating zero
static size_t write_callback(char *ptr, size_t size, size_t nmemb, void *userdata) {
	size_t len = MIN2(size * nmemb, 1023);
	memcpy(userdata, ptr, len);
	((char *)userdata)[len] = '\0';
	return size * nmemb;
}

static int downloadURLBuffer(char *url, char *buf, char *header, char *post) {
	int ret = -1;
	CURL *curl = curl_easy_init();
	if (curl) {
		curl_easy_setopt(curl, CURLOPT_URL, url);
		struct curl_slist *headers = NULL;
		if (header) {
			headers = curl_slist_append(headers, header);
			curl_easy_setopt(curl, CURLOPT_HTTPHEADER, headers);
		}
		if (post) {
			curl_easy_setopt(curl, CURLOPT_POSTFIELDS, post);
			curl_easy_setopt(curl, CURLOPT_POSTFIELDSIZE, (long)strlen(post));
		}
		curl_easy_setopt(curl, CURLOPT_WRITEFUNCTION, write_callback);
		curl_easy_setopt(curl, CURLOPT_WRITEDATA, buf);
		ret = curl_easy_perform(curl);
		if (headers)
		curl_slist_free_all(headers);
		//PRINTF("Download (ret:%d) %s\n", ret, buf);
		curl_easy_cleanup(curl);
	}
	return ret;
}

static cJSON *jsonRead(char *path) {
	struct stat statTest;
	if (stat(path, &statTest) != 0 || statTest.st_size == 0)
		return NULL;
	int size = statTest.st_size + 16;
	char *sz = malloc(size + 1);
	strcpy(sz, "");
	FILE *f = fopen(path, "r");
	if (f) {
		int ret2 = fread(sz, 1, size, f);
		sz[ret2] = '\0';
		fclose(f);
	}
	cJSON *ret = cJSON_Parse(sz);
	free(sz);
	return ret;
}

static int authentify(const char *password) {
	cJSON *cloud = jsonRead(ADMIN_PATH "_config_/_core_.json");
	if (!cloud)
		return -1;
	if (!cJSON_HasObjectItem(cloud, "info")) {
		cJSON_Delete(cloud);
		return -1;
	}
	char username[256];
	snprintf(username, sizeof(username), "%s", cJSON_GetStringValue2(cloud, "info", "name"));
	cJSON_Delete(cloud);
	// cJSON escapes quotes and backslashes in the password
	cJSON *body = cJSON_CreateObject();
	cJSON_AddStringToObject(body, "username", username);
	cJSON_AddStringToObject(body, "password", password);
	char *post = cJSON_PrintUnformatted(body);
	cJSON_Delete(body);
	if (!post)
		return -1;
	char buf[1024] = "";
	int ret = downloadURLBuffer("http://localhost:8091/auth/sign-in/username", buf, "Content-Type: application/json", post);
	free(post);
	if (ret == 0) {
		ret = -2;
		cJSON *el = cJSON_Parse(buf);
		cJSON *el2 = cJSON_GetObjectItem(el, "user");
		if (el2) {
			char *username2 = cJSON_GetStringValue_(el2, "username");
			if (username2 && strcmp(username, username2) == 0)
				ret = 0;
		} else if (cJSON_IsTrue(cJSON_GetObjectItem(el, "twoFactorRedirect")))
			ret = 0;
		cJSON_Delete(el);
	}
	//PRINTF("authentify %d\n", ret);
	return ret;
}

// One-time token from Better Auth /auth/ssh/token, only valid for webssh2 and wetty (both through sshd) and cockpit from localhost
static int tokenCheck(pam_handle_t *pamh, const char *password) {
	const char *service = NULL;
	const char *rhost = NULL;
	pam_get_item(pamh, PAM_SERVICE, (const void **)&service);
	pam_get_item(pamh, PAM_RHOST, (const void **)&rhost);
	if (!service || (strcmp(service, "sshd") != 0 && strcmp(service, "cockpit") != 0))
		return -1;
	// cockpit-ws listens on [::]:9090 so an IPv4 peer shows up as v4-mapped
	if (!rhost || (strcmp(rhost, "127.0.0.1") != 0 && strcmp(rhost, "::1") != 0 && strcmp(rhost, "::ffff:127.0.0.1") != 0))
		return -1;
	cJSON *body = cJSON_CreateObject();
	cJSON_AddStringToObject(body, "token", password);
	char *post = cJSON_PrintUnformatted(body);
	cJSON_Delete(body);
	if (!post)
		return -1;
	char buf[1024] = "";
	int ret = downloadURLBuffer("http://localhost:8091/auth/ssh/verify", buf, "Content-Type: application/json", post);
	free(post);
	if (ret != 0)
		return -1;
	cJSON *el = cJSON_Parse(buf);
	char *status = cJSON_GetStringValue_(el, "status");
	ret = status && strcmp(status, "success") == 0 ? 0 : -1;
	cJSON_Delete(el);
	return ret;
}

PAM_EXTERN int pam_sm_authenticate(pam_handle_t *pamh, int flags, int argc, const char **argv) {
	const char *username;
	int retval = pam_get_user(pamh, &username, NULL);
	if (retval != PAM_SUCCESS)
		return retval;
	const char *password;
	retval = pam_get_authtok(pamh, PAM_AUTHTOK, &password, NULL);
	if (retval != PAM_SUCCESS)
		return retval;
	if (username && password && strcmp(username, "admin") == 0) {
		if (strncmp(password, "_ssh_", 5) == 0)
			return tokenCheck(pamh, password) == 0 ? PAM_SUCCESS : PAM_AUTH_ERR;
		return authentify(password) == 0 ? PAM_SUCCESS : PAM_AUTH_ERR;
	}
	return PAM_AUTH_ERR;
}

PAM_EXTERN int pam_sm_setcred(pam_handle_t *pamh, int flags, int argc, const char **argv) {
	return PAM_SUCCESS;
}

PAM_EXTERN int pam_sm_acct_mgmt(pam_handle_t *pamh, int flags, int argc, const char **argv) {
	return PAM_SUCCESS;
}
