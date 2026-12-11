import { Component } from '@angular/core';
import { Global } from '../env';

@Component({
	selector: 'app-pricing',
	templateUrl: 'pricing.page.html',
	standalone: false
})

export class Pricing {
L(st) { return this.global.mytranslate(st); }
LG(st) { return this.global.mytranslateG(st); }

billingPeriod: "month" | "year" = "month";

// [question, answer], translated in the template
faqs = [
	["Which option should I choose?", "If you have a Raspberry Pi 5, mAxI Free (Pi5) gives you everything for free, with your data at home. If you don't want any hardware, mAxI Plus gives you the same experience online. Choose mAxI Boost if you want lots of storage and AI without bringing your own key."],
	["What does lending my Pi5 CPU mean?", "When your Pi5 is idle, a small part of its CPU helps other users of the community. In exchange, you get free fair-usage AI tokens. Your data is never shared. If you prefer, bring your own AI key instead."],
	["What is BYOK?", "Bring Your Own Key: you use your own account and key from the AI provider of your choice, and you pay it directly according to your usage."],
	["What does fair-usage AI mean?", "Generous AI tokens for normal everyday personal use. Fair-usage protects the service against abuse so that everybody enjoys a fast AI."],
	["What happens to my data in the free p2p trial?", "The p2p trial is ephemeral: your data is erased when the trial ends. Use mAxI Free (Pi5), Plus or Boost to keep your data."],
	["Why do I need a real email and no VPN to register to the free p2p trial?", "The free trial is offered by the community. A real email address and a real IP address help us keep it free and fair for everybody, by stopping spam and abuse."],
	["Is my data private?", "Yes. Your apps and data run in your own private space, on your Pi5 at home or on resources reserved for you with Plus and Boost."],
	["Which payment methods are accepted?", "Payments are securely processed by Stripe: credit card, US bank account, Klarna and Cash App. Pay yearly and get 2 months free."]
];

constructor(public global: Global) {}

setBillingPeriod(period: "month" | "year") {
	this.billingPeriod = period;
}

priceFor(product: "plus" | "boost" | "home") {
	if (product == "home")
		return "$500.00";
	if (product == "boost")
		return this.billingPeriod == "year" ? "$250" : "$25";
	return this.billingPeriod == "year" ? "$100" : "$10";
}

discountLabel() {
	return this.billingPeriod == "year" ? "17%" : "0%";
}

}
