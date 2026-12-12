#ifndef UI_H
#define UI_H

//Functions
void uiScreenInit();
void uiScreenWelcome();
void uiScreenSleep();
void uiScreenHome();
void uiScreenSetup();
void uiScreenQrSetup();
void uiScreenQrLogin();
void uiScreenTips();
void uiScreenShutdown();
void uiScreenBye();
void uiScreenMessage();
void uiScreenOtp(int expiration);
void uiScreenSlaveNotConnected();
void uiScreenHardReset();
int uiTipsNb();
void uiUpdate();

#endif
