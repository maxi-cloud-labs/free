#include <stdlib.h>
#include <stdio.h>
#include <stdint.h>
#include <string.h>
#include <time.h>
#include <sys/statvfs.h>
#include "logic.h"
#include "macro.h"
#include "cJSON.h"
#include "state.h"
#include "language.h"
#ifndef WEB
#include <unistd.h>
#include <dirent.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/time.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <linux/wireless.h>
#include "common.h"
#include "json.h"
#endif

//Global variables
stateS state;
cJSON *stateCloud;

//Functions
void stateDefault() {
	state.otp = 0;
	state.current = 0;
	state.previous = 0;
	state.homePos = 0;
	state.tipsPos = 0;
	state.messageNb = 0;
	state.messageOK = 0;
	state.setupPercentage = 0;
#if !defined(DESKTOP) && !defined(WEB)
	state.rotation = 3;
#else
	state.rotation = 0;
#endif
	state.sleepKeepLed = 0;
	state.noBuzzer = 0;
	state.setupDone = 0;
	state.language = 0;
	memset(state.cpuHistory, STATE_NONE, sizeof(state.cpuHistory));
}

void stateDump() {
	PRINTF("state otp: %d\n", state.otp);
	PRINTF("state current: %d\n", state.current);
	PRINTF("state previous: %d\n", state.previous);
	PRINTF("state homePos: %d\n", state.homePos);
	PRINTF("state tipsPos: %d\n", state.tipsPos);
	PRINTF("state messageNb: %d\n", state.messageNb);
	PRINTF("state messageOK: %d\n", state.messageOK);
	PRINTF("state setupPercentage: %d\n", state.setupPercentage);
	PRINTF("state rotation: %d\n", state.rotation);
	PRINTF("state sleepKeepLed: %d\n", state.sleepKeepLed);
	PRINTF("state noBuzzer: %d\n", state.noBuzzer);
	PRINTF("state setupDone: %d\n", state.setupDone);
	PRINTF("state language: %d\n", state.language);
}

void stateLoad_(char *sz) {
	cJSON_Delete(stateCloud);
	stateCloud = NULL;
	if (sz)
		stateCloud = cJSON_Parse(sz);
#ifndef WEB 
	else
		stateCloud = jsonRead(ADMIN_PATH "_config_/_core_.json");
#endif
	if (stateCloud == NULL)
		stateCloud = cJSON_CreateObject();
	if (cJSON_HasObjectItem(stateCloud, "hardware") && cJSON_HasObjectItem(cJSON_GetObjectItem(stateCloud, "hardware"), "dongle")) {
		state.noBuzzer = 0;
		//state.rotation = 0;
		state.sleepKeepLed = 0;
	}
	if (cJSON_HasObjectItem(stateCloud, "info") && cJSON_HasObjectItem(cJSON_GetObjectItem(stateCloud, "info"), "setup")) {
		char *s = cJSON_GetStringValue2(stateCloud, "info", "setup");
		state.setupDone = strcmp(s, "done2") == 0 ? 4 : strcmp(s, "progress2") == 0 ? 3 : strcmp(s, "done1") == 0 ? 2 : strcmp(s, "progress1") == 0 ? 1 : 0;
	}
	if (cJSON_HasObjectItem(stateCloud, "info") && cJSON_HasObjectItem(cJSON_GetObjectItem(stateCloud, "info"), "language")) {
		int i = languageIndex(cJSON_GetStringValue2(stateCloud, "info", "language"));
		if (i >= 0)
			state.language = i;
	}
}

void stateLoad() {
	stateLoad_(NULL);
}

static void historyPush(int v) {
	memmove(state.cpuHistory, state.cpuHistory + 1, STATE_HISTORY - 1);
	state.cpuHistory[STATE_HISTORY - 1] = v;
}

#ifdef WEB
//Fake values for the web demo
static void updateStats() {
	static int n = 0;
	state.storageTotal = 932 * 1000;
	state.storageUsed = 412 * 1000;
	state.temperature = 54;
	state.cpuUsed = 8 + (n * 7) % 23;
	state.memTotal = 8 * 1024;
	state.memUsedMB = 3200;
	state.memUsed = 100 * state.memUsedMB / state.memTotal;
	state.swapTotal = 2 * 1024;
	state.swapUsedMB = 200;
	state.procs = 142;
	state.load[0] = 42;
	state.load[1] = 31;
	state.load[2] = 20;
	state.wifiSignal = -58;
	state.ethernet = 0;
	state.cloud = STATUS_OK;
	snprintf(state.ssid, sizeof(state.ssid), "%s", "MyHomeWiFi");
	if (n++ == 0)
		for (int i = 0; i < STATE_HISTORY; i++)
			historyPush(8 + (i * 7) % 23);
	else
		historyPush(state.cpuUsed);
}
#else
static void readCpu(int push) {
	static unsigned long long prevTotal = 0, prevIdle = 0;
	unsigned long long user, nice, system, idleTick, iowait, irq, softirq, steal;
	FILE *fp = fopen("/proc/stat", "r");
	if (fp == NULL)
		return;
	int ret = fscanf(fp, "cpu %llu %llu %llu %llu %llu %llu %llu %llu", &user, &nice, &system, &idleTick, &iowait, &irq, &softirq, &steal);
	fclose(fp);
	if (ret != 8)
		return;
	unsigned long long idle = idleTick + iowait;
	unsigned long long total = user + nice + system + idleTick + iowait + irq + softirq + steal;
	// Usage over the last period, since boot for the very first sample
	if (total > prevTotal) {
		state.cpuUsed = (total - prevTotal - (idle - prevIdle)) * 100 / (total - prevTotal);
		if (push)
			historyPush(state.cpuUsed);
	}
	prevTotal = total;
	prevIdle = idle;
}

static void readMem() {
	unsigned long long memTotal = 0, memAvailable = 0, swapTotal = 0, swapFree = 0, v;
	char label[32];
	FILE *fp = fopen("/proc/meminfo", "r");
	if (fp == NULL)
		return;
	while (fscanf(fp, "%31s %llu kB", label, &v) == 2) {
		if (strcmp(label, "MemTotal:") == 0)
			memTotal = v;
		else if (strcmp(label, "MemAvailable:") == 0)
			memAvailable = v;
		else if (strcmp(label, "SwapTotal:") == 0)
			swapTotal = v;
		else if (strcmp(label, "SwapFree:") == 0)
			swapFree = v;
	}
	fclose(fp);
	if (memTotal == 0)
		return;
	state.memTotal = memTotal / 1024;
	state.memUsedMB = (memTotal - memAvailable) / 1024;
	state.memUsed = 100 * (memTotal - memAvailable) / memTotal;
	state.swapTotal = swapTotal / 1024;
	state.swapUsedMB = (swapTotal - swapFree) / 1024;
}

static void readProcs() {
	float l0, l1, l2;
	FILE *fp = fopen("/proc/loadavg", "r");
	if (fp) {
		if (fscanf(fp, "%f %f %f", &l0, &l1, &l2) == 3) {
			state.load[0] = l0 * 100;
			state.load[1] = l1 * 100;
			state.load[2] = l2 * 100;
		}
		fclose(fp);
	}
	int n = 0;
	DIR *dir = opendir("/proc");
	if (dir) {
		struct dirent *de;
		while ((de = readdir(dir)) != NULL)
			if (de->d_name[0] >= '0' && de->d_name[0] <= '9')
				n++;
		closedir(dir);
	}
	state.procs = n;
}

//SSID and signal of the first wireless interface, Ethernet carrier
static void readNetwork() {
	char iface[IFNAMSIZ] = "";
	int level = 0;
	state.wifiSignal = 0;
	state.ssid[0] = '\0';
	FILE *fp = fopen("/proc/net/wireless", "r");
	if (fp) {
		char line[256];
		// Two header lines, then "wlan0: 0000   70.  -40.  -256 ..."
		for (int i = 0; fgets(line, sizeof(line), fp) != NULL; i++)
			if (i >= 2 && sscanf(line, " %15[^:]: %*s %*f %d", iface, &level) == 2)
				break;
		fclose(fp);
	}
	if (iface[0]) {
		int sock = socket(AF_INET, SOCK_DGRAM, 0);
		if (sock >= 0) {
			char essid[IW_ESSID_MAX_SIZE + 1] = "";
			struct iwreq wrq;
			memset(&wrq, 0, sizeof(wrq));
			snprintf(wrq.ifr_name, sizeof(wrq.ifr_name), "%s", iface);
			wrq.u.essid.pointer = essid;
			wrq.u.essid.length = IW_ESSID_MAX_SIZE;
			if (ioctl(sock, SIOCGIWESSID, &wrq) == 0 && wrq.u.essid.length > 0) {
				essid[MIN2(wrq.u.essid.length, IW_ESSID_MAX_SIZE)] = '\0';
				snprintf(state.ssid, sizeof(state.ssid), "%s", essid);
				state.wifiSignal = RANGE(level, -127, -1);
			}
			close(sock);
		}
	}
	char sz[4];
	readString("/sys/class/net/eth0/%s", "carrier", sz, sizeof(sz));
	state.ethernet = sz[0] == '1';
}

//GET of http://127.0.0.1:port/path, body in buf, -1 on error
static int httpGet(int port, const char *path, char *buf, int size) {
	int fd = socket(AF_INET, SOCK_STREAM, 0);
	if (fd < 0)
		return -1;
	struct timeval tv = { 0, 300 * 1000 };
	setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, sizeof(tv));
	setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof(tv));
	struct sockaddr_in addr;
	memset(&addr, 0, sizeof(addr));
	addr.sin_family = AF_INET;
	addr.sin_port = htons(port);
	addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
	char req[256];
	int len = snprintf(req, sizeof(req), "GET %s HTTP/1.0\r\nHost: 127.0.0.1\r\n\r\n", path);
	int pos = 0;
	if (connect(fd, (struct sockaddr *)&addr, sizeof(addr)) == 0 && send(fd, req, len, MSG_NOSIGNAL) == len) {
		int ret;
		while (pos < size - 1 && (ret = read(fd, buf + pos, size - 1 - pos)) > 0)
			pos += ret;
	}
	close(fd);
	buf[pos] = '\0';
	char *body = strstr(buf, "\r\n\r\n");
	if (pos == 0 || body == NULL)
		return -1;
	memmove(buf, body + 4, strlen(body + 4) + 1);
	return 0;
}

//frpc admin API (webServer of frpc.toml): all the proxies running, some or none
static void readCloud() {
	char *server = cJSON_GetStringValue_(stateCloud, "server");
	int localOnly = cJSON_IsTrue(cJSON_GetObjectItem(cJSON_GetObjectItem(stateCloud, "info"), "localOnly"));
	char buf[16384];
	if (state.ssid[0] == '\0' && !state.ethernet) {
		state.cloud = STATUS_ERROR;
		return;
	}
	if (httpGet(7400, "/api/status", buf, sizeof(buf)) != 0) {
		// No frpc when the cloud VM is reached directly or for a local only cloud
		state.cloud = (server && server[0]) || localOnly ? STATUS_OK : STATUS_ERROR;
		return;
	}
	int running = 0, total = 0;
	cJSON *el = cJSON_Parse(buf), *type, *proxy;
	cJSON_ArrayForEach(type, el)
		cJSON_ArrayForEach(proxy, type) {
			char *status = cJSON_GetStringValue_(proxy, "status");
			total++;
			if (status && strcmp(status, "running") == 0)
				running++;
		}
	cJSON_Delete(el);
	state.cloud = total > 0 && running == total ? STATUS_OK : running > 0 ? STATUS_WARNING : STATUS_ERROR;
}

static void updateStats() {
	static int first = 1;
	struct statvfs buf;
#ifdef DESKTOP
	if (statvfs("/", &buf) == 0) {
#else
	if (statvfs("/disk", &buf) == 0) {
#endif
		state.storageTotal = (unsigned long long)buf.f_blocks * buf.f_frsize / 1000 / 1000;
		state.storageUsed = state.storageTotal - (unsigned long long)buf.f_bfree * buf.f_frsize / 1000 / 1000;
	}
	state.temperature = readTemperature() / 1000;
	readCpu(!first);
	readMem();
	readProcs();
	readNetwork();
	readCloud();
	first = 0;
}
#endif

//Called every STATE_PERIOD seconds, the CPU usage is measured between two calls
void updateStateStats() {
	if (slaveMode)
		return;
	updateStats();
}
