import { Component } from '@angular/core';
import { Global } from '../env';

@Component({
	selector: 'app-dongle',
	templateUrl: 'dongle.page.html',
	standalone: false
})

export class Dongle {
L(st) { return this.global.mytranslate(st); }
LG(st) { return this.global.mytranslateG(st); }

// [image, alt, title, text], translated in the template
plugs = [
	["assets/images/dongle-plug-laptop.jpg", "Dongle plugged in a laptop", "In your laptop", "Plug it into any USB-C port and your cloud travels with you."],
	["assets/images/dongle-plug-router.jpg", "Dongle plugged in a router", "In your router", "Powered by the USB port of your Internet box, online 24/7 at home."],
	["assets/images/dongle-plug-outlet.jpg", "Dongle plugged in an outlet", "In an outlet", "Any USB-C charger will do. Put it anywhere your Wi-Fi reaches."]
];

// [question, answer], translated in the template
faqs = [
	["What is the mAxI Dongle?", "A tiny computer, the size of a matchbox, with everything preinstalled: your private cloud, all the apps, your AI. You plug it in, it's working."],
	["Do I need to install anything?", "No. The dongle is a turnkey solution with zero setup. Plug it in, scan the QR code on its screen and choose your name. That's it."],
	["What is the difference with mAxI Free (Pi5)?", "Same experience, no assembly: no board to buy, no case, no disk, no image to flash. The dongle comes ready with 1 TB of storage and a screen."],
	["Where is my data?", "On the dongle, at home or in your pocket. Your data never leaves your device."],
	["Is there a subscription?", "No. You pay the dongle once and enjoy all the apps for unlimited users. Use the optional free fair-usage AI when you lend your idle CPU, or bring your own AI key."],
	["When will it be available?", "The dongle is out of stock right now and should be available shortly. In the meantime, try mAxI for free with the p2p option."]
];

constructor(public global: Global) {}

}
