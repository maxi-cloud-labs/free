#ifndef STATE_H
#define STATE_H

//Define
#define STATE_HISTORY 60//CPU history, one sample per STATE_PERIOD
#define STATE_PERIOD 10//seconds
#define STATE_NONE 255
#define STATUS_ERROR 0
#define STATUS_WARNING 1
#define STATUS_OK 2

//Struct
//#pragma pack(push, 1)
typedef struct stateS {
	uint32_t otp;
	uint32_t storageUsed;//MB
	uint32_t storageTotal;//MB
	uint8_t cpuUsed;//%
	uint8_t memUsed;//%
	uint8_t temperature;//°C
	uint8_t current;
	uint8_t previous;
	uint8_t homePos;
	uint8_t tipsPos;
	uint8_t messageNb;
	uint8_t messageOK;
	uint8_t setupPercentage;
	uint8_t rotation;
	uint8_t sleepKeepLed;
	uint8_t noBuzzer;
	uint8_t setupDone;
	uint8_t language;
	//Appended fields, keep the beginning compatible with older mirrors (web demo)
	uint32_t memTotal;//MB
	uint32_t memUsedMB;//MB
	uint32_t swapTotal;//MB
	uint32_t swapUsedMB;//MB
	uint16_t procs;
	uint16_t load[3];//load average x100
	uint8_t cpuHistory[STATE_HISTORY];//% oldest first, STATE_NONE when not sampled yet
	int8_t wifiSignal;//dBm, 0 when unknown
	uint8_t ethernet;//1 when the cable is connected
	char ssid[33];
	uint8_t hardResetStep;
	uint8_t hardResetHold;//seconds
	uint8_t cloud;//STATUS_ERROR, STATUS_WARNING or STATUS_OK
} stateS;
//#pragma pack(pop)

//Global variables
extern stateS state;
extern cJSON *stateCloud;

//Global functions
void stateDefault();
void stateDump();
void stateLoad_(char *sz);
void stateLoad();
void updateStateStats();

#endif
