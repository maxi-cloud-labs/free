#include <stdlib.h>
#include <stdio.h>
#include <unistd.h>
#include <string.h>
#include <sys/stat.h>
#include <pthread.h>
//_Thread_local
#include "lvgl.h"
#include "macro.h"
#include "common.h"
#include "logic.h"
#include "backend.h"
#include "ui.h"
#include "cJSON.h"
#include "state.h"
#include "communication.h"
#ifndef WEB
#include "password.h"
#include "comAuth.h"
#endif

//Public variable
int slaveMode = 0;
char *string_;

//Private variables
_Thread_local static int mainUIThread = 0;

static void logicHardResetSend();

//Functions
void logicUIThread() {
	mainUIThread = 1;
}

void logicKey(int key, int longPress) {
	if (slaveMode) {
		cJSON *el = cJSON_CreateObject();
		cJSON_AddStringToObject(el, "a", "key");
		cJSON_AddNumberToObject(el, "k", key);
		cJSON_AddNumberToObject(el, "l", longPress);
		communicationJSON(el);
		cJSON_Delete(el);
		return;
	}

	if (state.current == LOGIC_WELCOME) {//Rotations, OK
		if (longPress && key == LV_KEY_UP)
			logicSleep(0);
		else if (longPress && key == LV_KEY_DOWN)
			logicShutdown();
		else if (key == LV_KEY_UP) {
			if (backendRotate(1) == 0)
				logicWelcome();
		} else if (key == LV_KEY_DOWN) {
			if (backendRotate(-1) == 0)
				logicWelcome();
		} else if (key == LV_KEY_LEFT) {
			if (backendRotate(-1) == 0)
				logicWelcome();
		} else if (key == LV_KEY_RIGHT) {
			if (state.setupDone)
				logicHome(-1, 0);
			else
				logicQrSetup();
		}
	} else if (state.current == LOGIC_SLEEP) {
#ifndef DESKTOP
		system("/usr/local/modules/_core_/leds.sh -b 1 -l normal");
#endif
		logicHome(-1, 0);
	} else if (state.current == LOGIC_HOME) {//Rotations, Tips, Next
		if (longPress && key == LV_KEY_UP)
			logicSleep(0);
		else if (longPress && key == LV_KEY_DOWN)
			logicShutdown();
		else if (key == LV_KEY_UP) {
			if (backendRotate(1) == 0)
				logicHome(-1, 0);
		} else if (key == LV_KEY_DOWN) {
			if (backendRotate(-1) == 0)
				logicHome(-1, 0);
		} else if (key == LV_KEY_LEFT)
			logicTips(0, 0);
		else if (key == LV_KEY_RIGHT)
			logicHome(-1, 1);
	} else if (state.current == LOGIC_SETUP) {
	} else if (state.current == LOGIC_QR_SETUP) {//Done
		if (key == LV_KEY_RIGHT)
			logicWelcome();
	} else if (state.current == LOGIC_QR_LOGIN) {//Done
		if (key == LV_KEY_RIGHT)
			logicHome(0, 0);
	} else if (state.current == LOGIC_TIPS) {//Back, Setup, Previous, Next
		if (key == LV_KEY_UP)
			logicHome(-1, 0);
		else if (key == LV_KEY_DOWN)
			logicHome(HOME_CLOUD, 0);
		else if (key == LV_KEY_LEFT)
			logicTips(-1, -1);
		else if (key == LV_KEY_RIGHT)
			logicTips(-1, 1);
	} else if (state.current == LOGIC_OTP) {//Cancel
		if (key == LV_KEY_LEFT)
			logicOtpFinished();
	} else if (state.current == LOGIC_SHUTDOWN) {//Yes, No
		if (key == LV_KEY_LEFT)
			logicHome(0, 0);
		else if (key == LV_KEY_RIGHT)
			logicBye();
	} else if (state.current == LOGIC_BYE) {
	} else if (state.current == LOGIC_SLAVENOTCONNECTED) {
	} else if (state.current == LOGIC_HARDRESET) {//No, Yes or OK
		if (state.hardResetStep == HARDRESET_CONFIRM && key == LV_KEY_LEFT)
			logicHardResetCancel();
		else if (state.hardResetStep == HARDRESET_CONFIRM && key == LV_KEY_RIGHT)
			logicHardResetSend();
		else if (state.hardResetStep == HARDRESET_FAILED && key == LV_KEY_RIGHT)
			logicHardResetCancel();
	} else if (state.current == LOGIC_MESSAGE)
		logicHome(0, 0);
}

void logicUpdate() {
#ifndef WEB
	if (!mainUIThread) {
		unsigned long value = 1;
		int ret = write(eventFdUI, &value, sizeof(value));
		return;
	}
#endif
	static int first = 1;
	if (first) {
		uiScreenInit();
		first = 0;
	}
	if (state.current == LOGIC_WELCOME)
		uiScreenWelcome();
	else if (state.current == LOGIC_SLEEP)
		uiScreenSleep();
	else if (state.current == LOGIC_HOME)
		uiScreenHome();
	else if (state.current == LOGIC_SETUP)
		uiScreenSetup();
	else if (state.current == LOGIC_QR_SETUP)
		uiScreenQrSetup();
	else if (state.current == LOGIC_QR_LOGIN)
		uiScreenQrLogin();
	else if (state.current == LOGIC_TIPS)
		uiScreenTips();
	else if (state.current == LOGIC_SHUTDOWN)
		uiScreenShutdown();
	else if (state.current == LOGIC_BYE)
		uiScreenBye();
	else if (state.current == LOGIC_MESSAGE)
		uiScreenMessage();
	else if (state.current == LOGIC_OTP)
		uiScreenOtp(59);
	else if (state.current == LOGIC_SLAVENOTCONNECTED)
		uiScreenSlaveNotConnected();
	else if (state.current == LOGIC_HARDRESET)
		uiScreenHardReset();

	if (!slaveMode && communicationConnected)
		communicationState();
}

void logicWelcome() {
	PRINTF("Logic: Welcome rot:%d\n", state.rotation);
	state.current = LOGIC_WELCOME;
	logicUpdate();
}

void logicSleep(int autoSleep) {
	PRINTF("Logic: Sleep from %s\n", autoSleep ? "auto" : "user");
#ifndef DESKTOP
	if (state.sleepKeepLed)
		system("/usr/local/modules/_core_/leds.sh -b 0 -l normal");
	else
		system("/usr/local/modules/_core_/leds.sh -b 0 -l off");
#endif
	state.current = LOGIC_SLEEP;
	logicUpdate();
}

void logicHome(int force, int incr) {
	if (force != -1)
		state.homePos = force;
	else
		state.homePos = (state.homePos + HOME_SCREENS + incr) % HOME_SCREENS;
	PRINTF("Logic: Home #%d rot:%d\n", state.homePos, state.rotation);
	state.current = LOGIC_HOME;
	logicUpdate();
}

void logicSetup(char *string, int percentage) {
	state.setupPercentage = percentage;
	string_ = string;
	PRINTF("Logic: Setup\n");
	state.current = LOGIC_SETUP;
	logicUpdate();
}

void logicQrSetup() {
	PRINTF("Logic: QR Setup\n");
	state.current = LOGIC_QR_SETUP;
	logicUpdate();
}

void logicQrLogin() {
	PRINTF("Logic: QR Login\n");
	state.current = LOGIC_QR_LOGIN;
	logicUpdate();
}

void logicTips(int force, int incr) {
	int size = uiTipsNb();
	if (force != -1)
		state.tipsPos = force;
	else
		state.tipsPos = (state.tipsPos + size + incr) % size;
	PRINTF("Logic: Tips #%d\n", state.tipsPos + 1);
	state.current = LOGIC_TIPS;
	logicUpdate();
}

void logicShutdown() {
	PRINTF("Logic: Shutdown\n");
	state.current = LOGIC_SHUTDOWN;
	logicUpdate();
}

static void *bye_t(void *arg) {
	usleep(1000 * 1000);
#ifdef DESKTOP
	cleanExit(0);
#else
	cleanExit(1);
#endif
	return 0;
}

void logicBye() {
	PRINTF("Logic: Bye\n");
#if !defined(DESKTOP) && !defined(WEB)
	pthread_t pth;
	pthread_create(&pth, NULL, bye_t, NULL);
#endif
	state.current = LOGIC_BYE;
	logicUpdate();
}

void logicMessage(int message, int ok) {
	state.messageNb = message;
	state.messageOK = ok;
	PRINTF("Logic: Message\n");
	state.current = LOGIC_MESSAGE;
	logicUpdate();
}

void logicOtp(int v, char *email) {
#ifndef WEB
	PRINTF("Logic: OTP%s %s\n", v != -1 ? " (forced)" : "(random)", email);
	if (v != -1)
		state.otp = v;
	else
		state.otp = oathCreate();
	buzzer(1);
	state.current = LOGIC_OTP;
	logicUpdate();
#endif
}

void logicOtpFinished() {
#ifndef WEB
	PRINTF("Logic: OTP finished\n");
	state.otp = 0;
	oathDelete();
	logicHome(0, 0);
#endif
}


void logicSlaveNotConnected() {
	PRINTF("Logic: Slave not connected\n");
	state.current = LOGIC_SLAVENOTCONNECTED;
	logicUpdate();
}

//Every STATE_PERIOD seconds: new stats, refresh of the home screens (the cloud one is static)
void logicStats() {
	updateStateStats();
	if (state.current == LOGIC_HOME && state.homePos != HOME_CLOUD)
		logicUpdate();
}

//Both bottom buttons held: everywhere except during setup and shutdown
int logicHardResetAllowed() {
	if (slaveMode)
		return 0;
	if (state.current == LOGIC_HARDRESET)
		return state.hardResetStep == HARDRESET_HOLD;
	return state.current != LOGIC_SETUP && state.current != LOGIC_SHUTDOWN && state.current != LOGIC_BYE && state.current != LOGIC_SLAVENOTCONNECTED;
}

void logicHardResetHold(int seconds) {
	state.hardResetHold = seconds;
	state.hardResetStep = seconds >= HARDRESET_SECONDS ? HARDRESET_CONFIRM : HARDRESET_HOLD;
	PRINTF("Logic: Hard reset %s %ds\n", state.hardResetStep == HARDRESET_CONFIRM ? "confirm" : "hold", seconds);
#ifndef WEB
	if (state.hardResetStep == HARDRESET_CONFIRM)
		buzzer(1);
#endif
	state.current = LOGIC_HARDRESET;
	logicUpdate();
}

void logicHardResetCancel() {
	PRINTF("Logic: Hard reset cancelled\n");
	if (state.setupDone)
		logicHome(-1, 0);
	else
		logicWelcome();
}

//better-auth asks reset.sh for /disk/reset.overlay and /disk/reset.admin, handled by the initramfs after a reboot
static void logicHardResetSend() {
	int ret = 0;
#ifndef WEB
	const char *sz = "{\"a\":\"hardreset\"}";
	ret = serverWriteDataAuth((unsigned char *)sz, strlen(sz));
#endif
	PRINTF("Logic: Hard reset %s\n", ret > 0 ? "sent" : "failed");
	state.hardResetStep = ret > 0 ? HARDRESET_SENT : HARDRESET_FAILED;
	logicUpdate();
}

