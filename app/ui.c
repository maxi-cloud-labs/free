#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <time.h>
#include "lvgl.h"
#include "macro.h"
#include "logic.h"
#include "ui.h"
#include "language.h"
#include "cJSON.h"
#include "state.h"

//Defines color
#define COLOR_BACKGROUND 0xffffff
#define COLOR_TEXT 0x101828
#define COLOR_LIGHT 0x0092ce
#define COLOR_DARK 0x013d7b
#define COLOR_EXTRA_DARK 0x011f5d
#define COLOR_WHITE 0xffffff
#define COLOR_TRACK 0xd5e6f3

//Private variable
/*
L("Scan the QR code of the last screen with your phone to open your mAxI.")
L("It's recommended to properly shutdown the device with a long press on the top right button.")
L("A long press on the top left button will sleep the screen and the led. The dongle will still function.")
L("New modules are added regularly. Check the web app to install them.")
L("You can recover a bricked dongle with the recovery tool (available on Windows, Linux and Mac).")
L("Press both bottom buttons at the same time for 10 seconds to reset and delete all the dongle data.")
L("Rotation is not supported on the web demo.")
L("Congratulations! mAxI is now ready")
*/
static char *szTips[] = {
"Scan the QR code of the last screen with your phone to open your mAxI.",
"It's recommended to properly shutdown the device with a long press on the top right button.",
"A long press on the top left button will sleep the screen and the led. The dongle will still function.",
"New modules are added regularly. Check the web app to install them.",
"You can recover a bricked dongle with the recovery tool (available on Windows, Linux and Mac).",
"Press both bottom buttons at the same time for 10 seconds to reset and delete all the dongle data.",
};

static char *szString[] = {
"Rotation is not supported on the web demo.",
"Congratulations! mAxI is now ready",
};

//Functions
//#define USE_IMG_FILE
#ifdef USE_IMG_FILE
#define img_cloud_ok "img/cloud_ok.png"
#define img_ethernet "img/ethernet.png"
#define img_icon_help "img/icon_help.png"
#define img_icon_left "img/icon_left.png"
#define img_icon_right "img/icon_right.png"
#define img_icon_right2 "img/icon_right2.png"
#define img_icon_shutdown "img/icon_shutdown.png"
#define img_icon_sleep "img/icon_sleep.png"
#define img_next "img/next.png"
#define img_ok "img/ok.png"
#define img_qrcode_scanme "img/qrcode_scanme.png"
#define img_reset "img/reset.png"
#define img_rotate "img/rotate.png"
#define img_temperature_ok "img/temperature_ok.png"
#define img_wait "img/wait.png"
#define img_wifi_ok "img/wifi_ok.png"
#else
#include "img/cloud_ok.h"
#include "img/ethernet.h"
#include "img/icon_help.h"
#include "img/icon_left.h"
#include "img/icon_right.h"
#include "img/icon_right2.h"
#include "img/icon_shutdown.h"
#include "img/icon_sleep.h"
#include "img/next.h"
#include "img/ok.h"
#include "img/qrcode_scanme.h"
#include "img/reset.h"
#include "img/rotate.h"
#include "img/temperature_ok.h"
#include "img/wait.h"
#include "img/wifi_ok.h"
#endif

static void set_angle(void *obj, int32_t v) {
	lv_arc_set_value((lv_obj_t *)obj, v);
}

//Dark blue, orange from 80%, red from 90%
static lv_color_t levelColor(int p) {
	if (p >= 90)
		return lv_palette_main(LV_PALETTE_RED);
	if (p >= 80)
		return lv_palette_main(LV_PALETTE_ORANGE);
	return lv_color_hex(COLOR_DARK);
}

//Label, scrolling when w > 0 and the text is too long
static lv_obj_t *text(const char *sz, int x, int y, int w, const lv_font_t *font, uint32_t color, lv_text_align_t align) {
	lv_obj_t *label = lv_label_create(lv_screen_active());
	lv_label_set_text(label, sz);
	lv_obj_set_pos(label, x, y);
	if (w > 0) {
		lv_obj_set_width(label, w);
		lv_label_set_long_mode(label, LV_LABEL_LONG_MODE_SCROLL_CIRCULAR);
	}
	lv_obj_set_style_text_font(label, font, 0);
	lv_obj_set_style_text_color(label, lv_color_hex(color), 0);
	lv_obj_set_style_text_align(label, align, 0);
	return label;
}

//Label on the left, value on the right after the label
static lv_obj_t *row(const char *label, const char *value, int y) {
	lv_obj_t *label0 = text(label, 4, y, 0, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_LEFT);
	lv_obj_update_layout(label0);
	int x = 4 + lv_obj_get_width(label0) + 6;
	return text(value, x, y, WIDTH - 4 - x, &lv_font_montserrat_10, COLOR_LIGHT, LV_TEXT_ALIGN_RIGHT);
}

//Wrapped text, in a smaller font when it is higher than h
static lv_obj_t *textWrap(const char *sz, int y, int h) {
	lv_obj_t *label = text(sz, 4, y, WIDTH - 8, &lv_font_montserrat_12, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
	lv_label_set_long_mode(label, LV_LABEL_LONG_MODE_WRAP);
	lv_obj_update_layout(label);
	if (lv_obj_get_height(label) > h)
		lv_obj_set_style_text_font(label, &lv_font_montserrat_10, 0);
	return label;
}

static lv_obj_t *gauge(int x, int y, int s, int w, int p) {
	lv_obj_t *arc = lv_arc_create(lv_screen_active());
	lv_arc_set_bg_angles(arc, 271, 270);
	lv_arc_set_value(arc, RANGE(p, 0, 100));
	lv_obj_set_size(arc, s, s);
	lv_obj_set_pos(arc, x, y);
	lv_obj_remove_style(arc, NULL, LV_PART_KNOB);
	lv_obj_remove_flag(arc, LV_OBJ_FLAG_CLICKABLE);
	lv_obj_set_style_arc_color(arc, lv_color_hex(COLOR_TRACK), LV_PART_MAIN);
	lv_obj_set_style_arc_color(arc, levelColor(p), LV_PART_INDICATOR);
	lv_obj_set_style_arc_width(arc, w, LV_PART_MAIN);
	lv_obj_set_style_arc_width(arc, w, LV_PART_INDICATOR);
	return arc;
}

static void bar(int x, int y, int w, int h, int p) {
	lv_obj_t *bar = lv_bar_create(lv_screen_active());
	lv_obj_remove_style_all(bar);
	lv_obj_set_size(bar, w, h);
	lv_obj_set_pos(bar, x, y);
	lv_bar_set_value(bar, RANGE(p, 0, 100), LV_ANIM_OFF);
	lv_obj_set_style_bg_opa(bar, LV_OPA_COVER, LV_PART_MAIN);
	lv_obj_set_style_bg_color(bar, lv_color_hex(COLOR_TRACK), LV_PART_MAIN);
	lv_obj_set_style_radius(bar, 3, LV_PART_MAIN);
	lv_obj_set_style_bg_opa(bar, LV_OPA_COVER, LV_PART_INDICATOR);
	lv_obj_set_style_bg_color(bar, levelColor(p), LV_PART_INDICATOR);
	lv_obj_set_style_radius(bar, 3, LV_PART_INDICATOR);
}

static void rect(int x, int y, int w, int h, uint32_t color, int radius) {
	lv_obj_t *obj = lv_obj_create(lv_screen_active());
	lv_obj_remove_style_all(obj);
	lv_obj_set_pos(obj, x, y);
	lv_obj_set_size(obj, w, h);
	lv_obj_set_style_bg_opa(obj, LV_OPA_COVER, 0);
	lv_obj_set_style_bg_color(obj, lv_color_hex(color), 0);
	lv_obj_set_style_radius(obj, radius, 0);
}

//4 bars, bottom at y + 9
static void signalBars(int x, int y, int dbm) {
	int n = dbm >= -55 ? 4 : dbm >= -65 ? 3 : dbm >= -75 ? 2 : 1;
	for (int i = 0; i < 4; i++)
		rect(x + i * 4, y + 6 - i * 2, 3, 3 + i * 2, i < n ? COLOR_DARK : COLOR_TRACK, 0);
}

//MB (1000) for the disk
static void diskText(char *sz, int size, uint32_t mb) {
	if (mb < 1000)
		snprintf(sz, size, "%u MB", mb);
	else if (mb < 10 * 1000)
		snprintf(sz, size, "%.1f GB", mb / 1000.0);
	else if (mb < 1000 * 1000)
		snprintf(sz, size, "%u GB", mb / 1000);
	else
		snprintf(sz, size, "%.1f TB", mb / 1000.0 / 1000.0);
}

//MiB for the memory
static void memText(char *sz, int size, uint32_t mb) {
	if (mb < 1024)
		snprintf(sz, size, "%u MB", mb);
	else
		snprintf(sz, size, "%.1f GB", mb / 1024.0);
}

static void circulaText(char *sz, int x, int y, int s) {
	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_long_mode(label0, LV_LABEL_LONG_MODE_SCROLL_CIRCULAR);
	lv_obj_set_pos(label0 , x, y);
	lv_obj_set_width(label0, s);
	lv_label_set_text(label0, sz);
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);

	static lv_style_t labelStyle;
	if (labelStyle.prop_cnt == 0)
		lv_style_init(&labelStyle);
	lv_style_set_text_font(&labelStyle, &lv_font_montserrat_12);
	lv_obj_add_style(label0, &labelStyle, LV_STATE_DEFAULT);
}

static void eventHandler(lv_event_t *e) {
	lv_event_code_t code = lv_event_get_code(e);
	if(code == LV_EVENT_CLICKED) {
		lv_obj_t *btn = lv_event_get_current_target(e);
		int key = (int)(unsigned long)lv_obj_get_user_data(btn);
		int longPress = lv_obj_get_y(btn) == 12;
		logicKey(key, longPress);
	}
}

static void buttonImg(int key, int longPress, const void *arg) {
	int posx, posy;
	if (longPress && key == LV_KEY_UP) {
		posx = 1;
		posy = 12;
	} else if (longPress && key == LV_KEY_DOWN) {
		posx = 117;
		posy = 12;
	} else if (key == LV_KEY_UP) {
		posx = 1;
		posy = 1;
	} else if (key == LV_KEY_DOWN) {
		posx = 117;
		posy = 1;
	}

	lv_obj_t *btn0 = lv_imgbtn_create(lv_screen_active());
	lv_imgbtn_set_src(btn0, LV_IMGBTN_STATE_RELEASED, NULL, arg, NULL);
	lv_obj_set_user_data(btn0, (void *)(unsigned long)key);
	lv_obj_set_pos(btn0, posx, posy);

	static lv_style_t btn0StylePressed;
	if (btn0StylePressed.prop_cnt == 0)
		lv_style_init(&btn0StylePressed);
	lv_style_set_img_recolor_opa(&btn0StylePressed, LV_OPA_30);
	lv_style_set_img_recolor(&btn0StylePressed, lv_color_black());
	lv_obj_add_style(btn0, &btn0StylePressed, LV_STATE_PRESSED);

	lv_obj_add_event_cb(btn0, eventHandler, LV_EVENT_ALL, NULL);
}

static void button(int pos, char *sz, const void *arg) {
	int posx, posy;
	if (pos == LV_KEY_LEFT) {
		posx = 1;
		posy = 112;
	} else if (pos == LV_KEY_RIGHT) {
		posx = 78;
		posy = 112;
	} else if (pos == LV_KEY_DOWN) {
		posx = 78;
		posy = 2;
	} else if (pos == LV_KEY_UP) {
		posx = 1;
		posy = 2;
	}

	lv_obj_t *btn0 = lv_button_create(lv_screen_active());
	lv_obj_set_user_data(btn0, (void *)(unsigned long)pos);
	lv_obj_set_pos(btn0, posx, posy);
	lv_obj_set_size(btn0, 49, 14);
	static lv_style_t btnStyle;
	if (btnStyle.prop_cnt == 0)
		lv_style_init(&btnStyle);
	lv_style_set_bg_color(&btnStyle, lv_color_hex(COLOR_DARK));
	lv_style_set_radius(&btnStyle, 4);
	lv_obj_add_style(btn0, &btnStyle, 0);
	lv_obj_add_event_cb(btn0, eventHandler, LV_EVENT_ALL, NULL);

	lv_obj_t *labelBtn0 = lv_label_create(btn0);
	lv_label_set_text(labelBtn0, sz);
	static lv_style_t labelStyleBtn0;
	if (labelStyleBtn0.prop_cnt == 0)
		lv_style_init(&labelStyleBtn0);
	lv_style_set_text_font(&labelStyleBtn0, &lv_font_montserrat_12);
	lv_style_set_text_color(&labelStyleBtn0, lv_color_hex(COLOR_WHITE));
	lv_obj_add_style(labelBtn0, &labelStyleBtn0, LV_STATE_DEFAULT);
	lv_obj_align_to(labelBtn0, btn0, LV_ALIGN_BOTTOM_MID, arg != NULL ? 6 : 0, 8);

	if (arg) {
		lv_obj_t *imgBtn0 = lv_image_create(lv_screen_active());
		lv_img_set_src(imgBtn0, arg);
		lv_obj_set_pos(imgBtn0, posx + 5, posy + 2);
	}
}

//Square button with a single character like "?"
static void buttonSmall(int pos, char *sz) {
	lv_obj_t *btn0 = lv_button_create(lv_screen_active());
	lv_obj_set_user_data(btn0, (void *)(unsigned long)pos);
	lv_obj_set_pos(btn0, pos == LV_KEY_LEFT ? 1 : WIDTH - 17, 112);
	lv_obj_set_size(btn0, 16, 14);
	lv_obj_set_style_bg_color(btn0, lv_color_hex(COLOR_DARK), 0);
	lv_obj_set_style_radius(btn0, 4, 0);
	lv_obj_set_style_pad_all(btn0, 0, 0);
	lv_obj_add_event_cb(btn0, eventHandler, LV_EVENT_ALL, NULL);

	lv_obj_t *labelBtn0 = lv_label_create(btn0);
	lv_label_set_text(labelBtn0, sz);
	lv_obj_set_style_text_font(labelBtn0, &lv_font_montserrat_12, 0);
	lv_obj_set_style_text_color(labelBtn0, lv_color_hex(COLOR_WHITE), 0);
	lv_obj_center(labelBtn0);
}

//Page dots between the bottom buttons
static void advancement(int pos, int nb) {
	int x = 47 - (nb - 1) * 7 / 2;
	for (int i = 0; i < nb; i++, x += 7)
		if (i == pos)
			rect(x - 3, 116, 7, 7, COLOR_DARK, LV_RADIUS_CIRCLE);
		else
			rect(x - 1, 118, 3, 3, COLOR_DARK, LV_RADIUS_CIRCLE);
}

static lv_obj_t *labelTime;
static lv_obj_t *imgNetwork, *imgCloud, *imgTemperature;

//The icons are green shapes recolored: green, yellow or red
static void statusIcon(lv_obj_t *img, const void *src, int status) {
	uint32_t colors[] = { 0xff0000, 0xffff00, 0x00ff00 };
	lv_image_set_src(img, src);
	lv_obj_set_style_image_recolor(img, lv_color_hex(colors[status]), 0);
	lv_obj_set_style_image_recolor_opa(img, LV_OPA_COVER, 0);
}

//Ethernet when the cable is connected, Wi-Fi yellow below -70 dBm, temperature yellow from 70°C and red from 80°C
static void uiBarStatus(int force) {
	static int last = -1;
	int ethernet = state.ethernet;
	int network = ethernet ? STATUS_OK : state.ssid[0] == '\0' ? STATUS_ERROR : state.wifiSignal < -70 ? STATUS_WARNING : STATUS_OK;
	int temperature = state.temperature >= 80 ? STATUS_ERROR : state.temperature >= 70 ? STATUS_WARNING : STATUS_OK;
	int cloud = RANGE(state.cloud, STATUS_ERROR, STATUS_OK);
	int current = ethernet << 6 | network << 4 | cloud << 2 | temperature;
	if (!force && current == last)
		return;
	last = current;
	statusIcon(imgNetwork, ethernet ? &img_ethernet : &img_wifi_ok, network);
	statusIcon(imgCloud, &img_cloud_ok, cloud);
	statusIcon(imgTemperature, &img_temperature_ok, temperature);
}
static void uiBarTime() {
	char sz[128];
	time_t timer;
	time(&timer);
	struct tm *tm_info = localtime(&timer);
	strftime(sz, 26, "%H:%M:%S\n%d %b", tm_info);
	lv_label_set_text(labelTime, sz);
}

static void uiBar() {
	lv_obj_t *rect = lv_obj_create(lv_screen_active());
	lv_obj_set_size(rect , 128, 23);
	lv_obj_set_pos(rect , 0, 0);
	lv_obj_set_style_bg_color(rect, lv_color_hex(COLOR_DARK), LV_PART_MAIN);
	lv_obj_set_style_radius(rect, 0, LV_PART_MAIN);
	lv_obj_set_style_border_width(rect, 0, LV_PART_MAIN | LV_STATE_DEFAULT);
	lv_obj_remove_flag(rect, LV_OBJ_FLAG_SCROLLABLE);

	buttonImg(LV_KEY_UP, 0, &img_icon_left);
	buttonImg(LV_KEY_DOWN, 0, &img_icon_right);
	buttonImg(LV_KEY_UP, 1, &img_icon_sleep);
	buttonImg(LV_KEY_DOWN, 1, &img_icon_shutdown);

	imgNetwork = lv_image_create(lv_screen_active());
	lv_obj_set_pos(imgNetwork, 14, 2);
	imgCloud = lv_image_create(lv_screen_active());
	lv_obj_set_pos(imgCloud, 34, 2);
	imgTemperature = lv_image_create(lv_screen_active());
	lv_obj_set_pos(imgTemperature, 52, 2);
	uiBarStatus(1);

	labelTime = lv_label_create(lv_screen_active());
	lv_obj_set_pos(labelTime, 66, 0);
	lv_obj_set_size(labelTime , 50, 24);
	static lv_style_t labelStyle1;
	if (labelStyle1.prop_cnt == 0)
		lv_style_init(&labelStyle1);
	lv_style_set_text_font(&labelStyle1, &lv_font_montserrat_10);
	lv_style_set_text_color(&labelStyle1, lv_color_hex(COLOR_WHITE));
	lv_obj_add_style(labelTime, &labelStyle1, LV_STATE_DEFAULT);
	lv_obj_set_style_text_align(labelTime, LV_TEXT_ALIGN_CENTER, 0);

	uiBarTime();
}

void uiScreenInit() {
	lv_obj_set_style_bg_color(lv_screen_active(), lv_color_hex(COLOR_BACKGROUND), LV_PART_MAIN);
	lv_obj_set_style_text_color(lv_screen_active(), lv_color_hex(COLOR_TEXT), LV_PART_MAIN);
}

void uiScreenWelcome() {
	lv_obj_clean(lv_screen_active());
	uiBar();

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L("Welcome!"));
	lv_obj_set_width(label0, 128);
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_align(label0, LV_ALIGN_TOP_LEFT, 0, 27);

	lv_obj_t *label1 = lv_label_create(lv_screen_active());
	lv_label_set_text(label1, L("Use the buttons (except OK) to rotate the screen."));
	lv_obj_set_width(label1, 128);
	lv_obj_set_style_text_align(label1, LV_TEXT_ALIGN_CENTER, 0);
	static lv_style_t labelStyle1;
	if (labelStyle1.prop_cnt == 0)
		lv_style_init(&labelStyle1);
	lv_style_set_text_font(&labelStyle1, &lv_font_montserrat_10);
	lv_obj_add_style(label1, &labelStyle1, LV_STATE_DEFAULT);
	lv_obj_align(label1, LV_ALIGN_TOP_LEFT, 0, 46);

	lv_obj_t *label2 = lv_label_create(lv_screen_active());
	lv_label_set_text(label2, L("Press long on the top buttons to turn off the screen or shutdown."));
	lv_obj_set_width(label2, 128);
	lv_obj_set_style_text_align(label2, LV_TEXT_ALIGN_CENTER, 0);
	static lv_style_t labelStyle2;
	if (labelStyle2.prop_cnt == 0)
		lv_style_init(&labelStyle2);
	lv_style_set_text_font(&labelStyle2, &lv_font_montserrat_10);
	lv_obj_add_style(label2, &labelStyle2, LV_STATE_DEFAULT);
	lv_obj_align(label2, LV_ALIGN_TOP_LEFT, 0, 73);

	button(LV_KEY_LEFT, L("Rot."), &img_icon_right2);
	button(LV_KEY_RIGHT, L("OK"), NULL);
}

void uiScreenSleep() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L("Sleeping..."));
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_set_width(label0, 128);
	lv_obj_center(label0);

	button(LV_KEY_RIGHT, L("Exit"), NULL);
}

static int percent(uint32_t used, uint32_t total) {
	return total ? (unsigned long long)used * 100 / total : 0;
}

static char *cloudString(char *key) {
	char *sz = cJSON_GetStringValue2(stateCloud, "info", key);
	return sz ? sz : "";
}

static char *ipString(char *key) {
	char *sz = cJSON_GetStringValue_(stateCloud, key);
	return sz && sz[0] ? sz : "-";
}

//Gauge with its percentage inside and its name below
static void overviewGauge(int x, char *name, int p) {
	char sz[8];
	lv_obj_t *arc = gauge(x, 27, 38, 4, p);
	snprintf(sz, sizeof(sz), "%d%%", p);
	lv_obj_t *label = text(sz, 0, 0, 0, &lv_font_montserrat_12, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
	lv_obj_align_to(label, arc, LV_ALIGN_CENTER, 0, 0);
	text(name, x - 2, 67, 42, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
}

static void homeOverview() {
	char sz[64];
	overviewGauge(3, L("CPU"), state.cpuUsed);
	overviewGauge(45, L("RAM"), state.memUsed);
	overviewGauge(87, L("Disk"), percent(state.storageUsed, state.storageTotal));
	snprintf(sz, sizeof(sz), L("%d processes"), state.procs);
	text(sz, 0, 84, WIDTH, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
	snprintf(sz, sizeof(sz), L("Swap %d%%"), percent(state.swapUsedMB, state.swapTotal));
	text(sz, 0, 97, WIDTH, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
}

//Usage of the last 10 minutes, one bar per sample
static void homeCpu() {
	char sz[64];
	snprintf(sz, sizeof(sz), "%s %d%%", L("CPU"), state.cpuUsed);
	text(sz, 4, 25, 0, &lv_font_montserrat_14, COLOR_TEXT, LV_TEXT_ALIGN_LEFT);
	snprintf(sz, sizeof(sz), "%d°C", state.temperature);
	text(sz, 64, 27, 60, &lv_font_montserrat_12, COLOR_LIGHT, LV_TEXT_ALIGN_RIGHT);

	lv_obj_t *chart = lv_chart_create(lv_screen_active());
	lv_obj_set_pos(chart, 2, 43);
	lv_obj_set_size(chart, 124, 52);
	lv_chart_set_type(chart, LV_CHART_TYPE_BAR);
	lv_chart_set_point_count(chart, STATE_HISTORY);
	lv_chart_set_axis_range(chart, LV_CHART_AXIS_PRIMARY_Y, 0, 100);
	lv_chart_set_div_line_count(chart, 3, 0);
	lv_obj_set_style_border_color(chart, lv_color_hex(COLOR_DARK), LV_PART_MAIN);
	lv_obj_set_style_border_width(chart, 1, LV_PART_MAIN);
	lv_obj_set_style_radius(chart, 3, LV_PART_MAIN);
	lv_obj_set_style_pad_all(chart, 1, LV_PART_MAIN);
	lv_obj_set_style_pad_column(chart, 0, LV_PART_MAIN);
	lv_obj_set_style_pad_column(chart, 0, LV_PART_ITEMS);
	lv_obj_set_style_line_color(chart, lv_color_hex(COLOR_TRACK), LV_PART_MAIN);
	lv_obj_set_style_radius(chart, 0, LV_PART_ITEMS);
	lv_chart_series_t *ser = lv_chart_add_series(chart, lv_color_hex(COLOR_LIGHT), LV_CHART_AXIS_PRIMARY_Y);
	for (int i = 0; i < STATE_HISTORY; i++)
		lv_chart_set_series_value_by_id(chart, ser, i, state.cpuHistory[i] == STATE_NONE ? LV_CHART_POINT_NONE : state.cpuHistory[i]);
	lv_chart_refresh(chart);

	snprintf(sz, sizeof(sz), "%s %d.%02d %d.%02d %d.%02d", L("Load"), state.load[0] / 100, state.load[0] % 100, state.load[1] / 100, state.load[1] % 100, state.load[2] / 100, state.load[2] % 100);
	text(sz, 4, 97, 120, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_LEFT);
}

static void memoryRow(char *name, uint32_t used, uint32_t total, int y) {
	char sz[64], szUsed[16], szTotal[16];
	memText(szUsed, sizeof(szUsed), used);
	memText(szTotal, sizeof(szTotal), total);
	snprintf(sz, sizeof(sz), "%s / %s", szUsed, szTotal);
	row(name, total ? sz : "-", y);
	bar(4, y + 14, 120, 8, percent(used, total));
}

static void homeMemory() {
	char sz[16];
	memoryRow(L("RAM"), state.memUsedMB, state.memTotal, 26);
	memoryRow(L("Swap"), state.swapUsedMB, state.swapTotal, 54);
	snprintf(sz, sizeof(sz), "%d", state.procs);
	row(L("Processes"), sz, 84);
}

static void homeStorage() {
	char sz[64], szUsed[16], szTotal[16];
	int p = percent(state.storageUsed, state.storageTotal);
	lv_obj_t *arc = gauge(36, 25, 56, 6, p);
	snprintf(sz, sizeof(sz), "%d%%", p);
	lv_obj_t *label0 = text(sz, 0, 0, 0, &lv_font_montserrat_16, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
	lv_obj_align_to(label0, arc, LV_ALIGN_CENTER, 0, -5);
	lv_obj_t *label1 = text(L("Disk"), 0, 0, 0, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
	lv_obj_align_to(label1, arc, LV_ALIGN_CENTER, 0, 9);

	diskText(szUsed, sizeof(szUsed), state.storageUsed);
	diskText(szTotal, sizeof(szTotal), state.storageTotal);
	snprintf(sz, sizeof(sz), "%s / %s", szUsed, szTotal);
	text(sz, 0, 83, WIDTH, &lv_font_montserrat_12, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
	diskText(szUsed, sizeof(szUsed), state.storageTotal - state.storageUsed);
	snprintf(sz, sizeof(sz), L("%s free"), szUsed);
	text(sz, 0, 98, WIDTH, &lv_font_montserrat_10, COLOR_LIGHT, LV_TEXT_ALIGN_CENTER);
}

static void homeNetwork() {
	char sz[32];
	row(L("Wi-Fi"), state.ssid[0] ? state.ssid : (char *)L("Not connected"), 27);
	if (state.ssid[0]) {
		text(L("Signal"), 4, 41, 0, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_LEFT);
		signalBars(54, 43, state.wifiSignal);
		snprintf(sz, sizeof(sz), "%d dBm", state.wifiSignal);
		text(sz, 72, 41, 52, &lv_font_montserrat_10, COLOR_LIGHT, LV_TEXT_ALIGN_RIGHT);
	}
	row(L("Ethernet"), state.ethernet ? L("Connected") : L("Not connected"), 55);
	rect(4, 71, 120, 1, COLOR_TRACK, 0);
	row(L("Local"), ipString("ipLocal"), 77);
	row(L("Public"), ipString("ipExtern"), 91);
}

//QR code of the main URL, short URL and custom domain
static void homeCloud() {
	char *name = cloudString("name");
	char *shortname = cloudString("shortname");
	char *domain = cloudString("domain");
	char sz[128];
	if (name[0] == '\0') {
		lv_obj_t *label = text(L("Not configured yet"), 0, 0, WIDTH - 8, &lv_font_montserrat_12, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
		lv_label_set_long_mode(label, LV_LABEL_LONG_MODE_WRAP);
		lv_obj_align(label, LV_ALIGN_CENTER, 0, 0);
		return;
	}
	snprintf(sz, sizeof(sz), "https://%s." MAIN_DOMAIN, name);
	// lv_qrcode_update adds versions to fill the extra pixels: exact size for 2 pixels per module.
	// Byte capacity of the versions 1 to 5 with the medium error correction of lv_qrcode
	int capacity[] = { 14, 26, 42, 62, 84 }, version = 1;
	while (version < 5 && strlen(sz) > capacity[version - 1])
		version++;
	int size = (version * 4 + 17) * 2;
	lv_obj_t *qr = lv_qrcode_create(lv_screen_active());
	lv_qrcode_set_size(qr, size);
	lv_qrcode_set_dark_color(qr, lv_color_hex(COLOR_EXTRA_DARK));
	lv_qrcode_set_light_color(qr, lv_color_hex(COLOR_WHITE));
	lv_qrcode_update(qr, sz, strlen(sz));
	lv_obj_set_pos(qr, 4, 31);

	int x = size + 8;
	text(name, x, 28, WIDTH - 2 - x, &lv_font_montserrat_12, COLOR_DARK, LV_TEXT_ALIGN_LEFT);
	text("." MAIN_DOMAIN, x, 43, WIDTH - 2 - x, &lv_font_montserrat_10, COLOR_DARK, LV_TEXT_ALIGN_LEFT);
	if (shortname[0]) {
		text(L("Short"), x, 60, WIDTH - 2 - x, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_LEFT);
		snprintf(sz, sizeof(sz), "%s." SHORT_DOMAIN, shortname);
		text(sz, x, 72, WIDTH - 2 - x, &lv_font_montserrat_10, COLOR_LIGHT, LV_TEXT_ALIGN_LEFT);
	}
	if (domain[0])
		row(L("Domain"), domain, size > 60 ? 97 : 93);
}

void uiScreenHome() {
	lv_obj_clean(lv_screen_active());
	uiBar();

	if (state.homePos == 0)
		homeOverview();
	else if (state.homePos == 1)
		homeCpu();
	else if (state.homePos == 2)
		homeMemory();
	else if (state.homePos == 3)
		homeStorage();
	else if (state.homePos == 4)
		homeNetwork();
	else if (state.homePos == HOME_CLOUD)
		homeCloud();

	buttonSmall(LV_KEY_LEFT, "?");
	button(LV_KEY_RIGHT, L("Next"), NULL);
	advancement(state.homePos, HOME_SCREENS);
}

void uiScreenSetup() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t * spinner = lv_spinner_create(lv_screen_active());
	static lv_style_t arcStyle0;
	if (arcStyle0.prop_cnt == 0)
		lv_style_init(&arcStyle0);
	lv_style_set_arc_width(&arcStyle0, 5);
	lv_style_set_arc_color(&arcStyle0, lv_color_hex(COLOR_DARK));
	static lv_style_t arcStyle1;
	if (arcStyle1.prop_cnt == 0)
		lv_style_init(&arcStyle1);
	lv_style_set_arc_width(&arcStyle1, 5);
	lv_style_set_arc_color(&arcStyle1, lv_color_hex(COLOR_LIGHT));
	lv_obj_set_size(spinner, 50, 50);
	lv_obj_center(spinner);
	lv_spinner_set_anim_params(spinner, 1000, 200);
	lv_obj_add_style(spinner, &arcStyle0, LV_PART_INDICATOR);
	lv_obj_add_style(spinner, &arcStyle1, LV_PART_MAIN);

	char sz[8];
	sprintf(sz, L("%d%%"), state.setupPercentage);
	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, sz);
	lv_obj_set_width(label0, 128);
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_center(label0);
	static lv_style_t labelStyle0;
	if (labelStyle0.prop_cnt == 0)
		lv_style_init(&labelStyle0);
	lv_style_set_text_font(&labelStyle0, &lv_font_montserrat_16);
	lv_obj_add_style(label0, &labelStyle0, LV_STATE_DEFAULT);

	lv_obj_t *label1 = lv_label_create(lv_screen_active());
	lv_label_set_text(label1, L("Setup"));
	lv_obj_set_width(label1, 128);
	lv_obj_set_style_text_align(label1, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_set_pos(label1, 0, 2);
	static lv_style_t labelStyle1;
	if (labelStyle1.prop_cnt == 0)
		lv_style_init(&labelStyle1);
	lv_obj_add_style(label1, &labelStyle1, LV_STATE_DEFAULT);

	lv_obj_t *label2 = lv_label_create(lv_screen_active());
	if (state.setupPercentage == 0)
		lv_label_set_text(label2, L("Starting procedure"));
	else if (state.setupPercentage == 0)
		lv_label_set_text(label2, L("Finishing process"));
	else
		lv_label_set_text(label2, L("Preparing module"));
	lv_obj_set_width(label2, 128);
	lv_obj_set_style_text_align(label2, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_set_pos(label2, 0, 20);
	static lv_style_t labelStyle2;
	if (labelStyle2.prop_cnt == 0)
		lv_style_init(&labelStyle2);
	lv_style_set_text_font(&labelStyle2, &lv_font_montserrat_12);
	lv_obj_add_style(label2, &labelStyle2, LV_STATE_DEFAULT);

	lv_obj_t *label3 = lv_label_create(lv_screen_active());
#ifdef WEB
	lv_label_set_text(label3, "module");
#else
extern char *string_;
	lv_label_set_text(label3, string_);
#endif
	lv_obj_set_width(label3, 128);
	lv_obj_set_style_text_align(label3, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_set_pos(label3, 0, 92);
	static lv_style_t labelStyle3;
	if (labelStyle3.prop_cnt == 0)
		lv_style_init(&labelStyle3);
	lv_style_set_text_font(&labelStyle3, &lv_font_montserrat_12);
	lv_obj_add_style(label3, &labelStyle3, LV_STATE_DEFAULT);

	lv_obj_t *label4 = lv_label_create(lv_screen_active());
	lv_label_set_text(label4, L("Please wait..."));
	lv_obj_set_width(label4, 128);
	lv_obj_set_style_text_align(label4, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_set_pos(label4, 0, 110);
}

//Black on white, 3 pixels per module for these URLs of 24 characters (version 2: 25 modules)
static void qrcode(const char *url, int x, int y, int size) {
	lv_obj_t *qr = lv_qrcode_create(lv_screen_active());
	lv_qrcode_set_size(qr, size);
	lv_qrcode_set_dark_color(qr, lv_color_black());
	lv_qrcode_set_light_color(qr, lv_color_white());
	lv_qrcode_update(qr, url, strlen(url));
	lv_obj_set_pos(qr, x, y);
}

void uiScreenQrSetup() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t *imgNav0 = lv_image_create(lv_screen_active());
	lv_img_set_src(imgNav0, &img_qrcode_scanme);
	lv_obj_set_pos(imgNav0, 2, 2);
	qrcode("https://" MAIN_DOMAIN "/setup", 39, 14, 75);

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L("Setup"));
	lv_obj_set_pos(label0, 3, 114);
	static lv_style_t labelStyle0;
	if (labelStyle0.prop_cnt == 0)
		lv_style_init(&labelStyle0);
	lv_style_set_text_font(&labelStyle0, &lv_font_montserrat_10);
	lv_obj_add_style(label0, &labelStyle0, LV_STATE_DEFAULT);

	button(LV_KEY_RIGHT, L("Done"), NULL);
}

void uiScreenQrLogin() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t *imgNav0 = lv_image_create(lv_screen_active());
	lv_img_set_src(imgNav0, &img_qrcode_scanme);
	lv_obj_set_pos(imgNav0, 2, 2);
	qrcode("https://" MAIN_DOMAIN "/login", 39, 14, 75);

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L("Login "));
	lv_obj_set_pos(label0, 3, 114);
	static lv_style_t labelStyle0;
	if (labelStyle0.prop_cnt == 0)
		lv_style_init(&labelStyle0);
	lv_style_set_text_font(&labelStyle0, &lv_font_montserrat_10);
	lv_obj_add_style(label0, &labelStyle0, LV_STATE_DEFAULT);

	button(LV_KEY_RIGHT, L("Done"), NULL);
}

int uiTipsNb() {
	return sizeof(szTips) / sizeof(szTips[0]);
}

void uiScreenTips() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t *label0 = text(L(szTips[state.tipsPos]), 4, 0, WIDTH - 8, &lv_font_montserrat_10, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
	lv_label_set_long_mode(label0, LV_LABEL_LONG_MODE_WRAP);
	lv_obj_align(label0, LV_ALIGN_CENTER, 0, 0);

	lv_obj_t *label1 = lv_label_create(lv_screen_active());
	char sz2[16];
	sprintf(sz2, "%d/%d", state.tipsPos + 1, uiTipsNb());
	lv_label_set_text(label1, sz2);
	lv_obj_set_width(label1, 128);
	lv_obj_set_style_text_align(label1, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_align(label1, LV_ALIGN_BOTTOM_LEFT, 0, -3);
	static lv_style_t labelStyle1;
	if (labelStyle1.prop_cnt == 0)
		lv_style_init(&labelStyle1);
	lv_style_set_text_font(&labelStyle1, &lv_font_montserrat_10);
	lv_obj_add_style(label1, &labelStyle1, LV_STATE_DEFAULT);

	button(LV_KEY_UP, L("Back"), NULL);
	if (state.tipsPos == 0)
		button(LV_KEY_DOWN, L("Login"), NULL);
	button(LV_KEY_LEFT, L("Prev."), NULL);
	button(LV_KEY_RIGHT, L("Next"), NULL);
}

void uiScreenShutdown() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L("Are you sure to shutdown the dongle?"));
	lv_obj_set_width(label0, 128);
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_center(label0);

	button(LV_KEY_LEFT, L("No"), NULL);
	button(LV_KEY_RIGHT, L("Yes"), NULL);
}

void uiScreenBye() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L("Bye now!\nPlease be patient for a clean shutdown"));
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_set_width(label0, 90);
	lv_obj_center(label0);
}

void uiScreenMessage() {
	lv_obj_clean(lv_screen_active());

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L(szString[state.messageNb]));
	lv_obj_set_width(label0, 128);
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_center(label0);

	if (state.messageOK)
		button(LV_KEY_RIGHT, L("OK"), NULL);
}

void uiScreenOtp(int expiration) {
	static struct timespec start;
	if (expiration != -1) {
		clock_gettime(CLOCK_REALTIME, &start);
		start.tv_sec += expiration;
	}
	struct timespec now;
	clock_gettime(CLOCK_REALTIME, &now);
	int counter = start.tv_sec - now.tv_sec;
	if (counter <= 1) {
		logicOtpFinished();
		return;
	}

	lv_obj_clean(lv_screen_active());

	lv_obj_t *label0 = lv_label_create(lv_screen_active());
	lv_label_set_text(label0, L("Your code is"));
	lv_obj_set_width(label0, 128);
	lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_align(label0, LV_ALIGN_TOP_LEFT, 0, 4);
	static lv_style_t labelStyle1;
	if (labelStyle1.prop_cnt == 0)
		lv_style_init(&labelStyle1);
	lv_obj_add_style(label0, &labelStyle1, LV_STATE_DEFAULT);

	lv_obj_t *label1 = lv_label_create(lv_screen_active());
	char sz2[16];
	sprintf(sz2, "%03d %03d", (state.otp / 1000) % 1000, state.otp % 1000);
	lv_label_set_text(label1, sz2);
	lv_obj_set_width(label1, 128);
	lv_obj_set_style_text_align(label1, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_align(label1, LV_ALIGN_TOP_LEFT, 0, 22);
	static lv_style_t labelStyle2;
	if (labelStyle2.prop_cnt == 0)
		lv_style_init(&labelStyle2);
	lv_style_set_text_font(&labelStyle2, &lv_font_montserrat_30);
	lv_obj_add_style(label1, &labelStyle2, LV_STATE_DEFAULT);

	lv_obj_t *label2 = lv_label_create(lv_screen_active());
	char sz3[256];
	if (counter > 60)
		sprintf(sz3, L("Cancel the code\nif you didn't request.\nExpires in %dm %2ds"), counter / 60, counter % 60);
	else
		sprintf(sz3, L("Cancel the code\nif you didn't request.\nExpires in %2ds"), counter % 60);
	lv_label_set_text(label2, sz3);
	lv_obj_set_width(label2, 128);
	lv_obj_set_style_text_align(label2, LV_TEXT_ALIGN_CENTER, 0);
	lv_obj_align(label2, LV_ALIGN_TOP_LEFT, 0, 57);
	static lv_style_t labelStyle3;
	if (labelStyle3.prop_cnt == 0)
		lv_style_init(&labelStyle3);
	lv_style_set_text_font(&labelStyle3, &lv_font_montserrat_12);
	lv_obj_add_style(label2, &labelStyle3, LV_STATE_DEFAULT);

	button(LV_KEY_LEFT, L("Cancel"), NULL);
}

void uiScreenSlaveNotConnected() {
	lv_obj_clean(lv_screen_active());
	static int showMsg = 0;
	if (showMsg) {
		lv_obj_t *label0 = lv_label_create(lv_screen_active());
		lv_label_set_text(label0, L("Not connected"));
		lv_obj_set_width(label0, 128);
		lv_obj_set_style_text_align(label0, LV_TEXT_ALIGN_CENTER, 0);
		lv_obj_center(label0);
	}
	showMsg = 1;
}

void uiScreenHardReset() {
	lv_obj_clean(lv_screen_active());

	if (state.hardResetStep == HARDRESET_HOLD) {
		char sz[16];
		text(L("Hard reset"), 0, 10, WIDTH, &lv_font_montserrat_14, COLOR_DARK, LV_TEXT_ALIGN_CENTER);
		textWrap(L("Keep holding both buttons to erase all the data"), 34, 48);
		bar(14, 88, 100, 8, state.hardResetHold * 100 / HARDRESET_SECONDS);
		snprintf(sz, sizeof(sz), "%ds", HARDRESET_SECONDS - state.hardResetHold);
		text(sz, 0, 100, WIDTH, &lv_font_montserrat_12, COLOR_TEXT, LV_TEXT_ALIGN_CENTER);
		return;
	}

	char *sz = state.hardResetStep == HARDRESET_CONFIRM ? L("Erase all the data and reset the dongle?") : state.hardResetStep == HARDRESET_SENT ? L("Resetting the dongle.\nIt will restart shortly.") : L("Reset failed.\nPlease try again later.");
	lv_obj_t *label0 = textWrap(sz, 0, 96);
	lv_obj_align(label0, LV_ALIGN_CENTER, 0, -8);

	if (state.hardResetStep == HARDRESET_CONFIRM) {
		button(LV_KEY_LEFT, L("No"), NULL);
		button(LV_KEY_RIGHT, L("Yes"), NULL);
	} else if (state.hardResetStep == HARDRESET_FAILED)
		button(LV_KEY_RIGHT, L("OK"), NULL);
}

void uiUpdate() {
	if (state.current == LOGIC_WELCOME || state.current == LOGIC_HOME) {
		uiBarTime();
		uiBarStatus(0);
	}
	else if (state.current == LOGIC_OTP)
		uiScreenOtp(-1);
}
