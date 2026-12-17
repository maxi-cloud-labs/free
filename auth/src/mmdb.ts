import { readFileSync } from "fs";
import { isIPv4, isIPv6 } from "net";

// MaxMind DB reader (https://maxmind.github.io/MaxMind-DB/): binary search tree of the IP bits, then a data section
// of typed values. Only what a lookup needs: no cache of decoded records, the file stays in memory (3 MB for countries)

const METADATA_MARKER = Buffer.from("\xab\xcd\xefMaxMind.com", "latin1");

export class Mmdb {
buf: Buffer;
metadata: any;
nodeCount: number;
recordSize: number;
treeSize: number;
dataStart: number;
ipv4Start = 0;

constructor(path: string) {
	this.buf = readFileSync(path);
	const i = this.buf.lastIndexOf(METADATA_MARKER);
	if (i < 0)
		throw new Error("mmdb.ts: no metadata in " + path);
	// Metadata pointers are relative to its own start
	this.metadata = this.decode(i + METADATA_MARKER.length, i + METADATA_MARKER.length).value;
	this.nodeCount = this.metadata.node_count;
	this.recordSize = this.metadata.record_size;
	if (![24, 28, 32].includes(this.recordSize))
		throw new Error("mmdb.ts: record size " + this.recordSize);
	this.treeSize = this.recordSize * 2 / 8 * this.nodeCount;
	// 16 zero bytes between the tree and the data section
	this.dataStart = this.treeSize + 16;
	// IPv4 in an IPv6 tree: ::a.b.c.d, after 96 zero bits
	if (this.metadata.ip_version == 6) {
		let node = 0;
		for (let b = 0; b < 96 && node < this.nodeCount; b++)
			node = this.record(node, 0);
		this.ipv4Start = node;
	}
}

// Left (0) or right (1) record of a node
record(node: number, bit: number): number {
	const o = node * this.recordSize * 2 / 8;
	const b = this.buf;
	switch (this.recordSize) {
		case 24:
			return b.readUIntBE(o + bit * 3, 3);
		case 28:
			if (bit == 0)
				return ((b[o + 3] & 0xf0) << 20) | b.readUIntBE(o, 3);
			return ((b[o + 3] & 0x0f) << 24) | b.readUIntBE(o + 4, 3);
		default:
			return b.readUInt32BE(o + bit * 4);
	}
}

// Decoded record of an IP address, null if none
lookup(ip: string): any {
	let bytes: number[];
	if (isIPv4(ip))
		bytes = ip.split(".").map(Number);
	else if (isIPv6(ip))
		bytes = Mmdb.ipv6Bytes(ip);
	else
		return null;
	if (bytes.length == 16 && this.metadata.ip_version == 4)
		return null;
	let node = bytes.length == 4 ? this.ipv4Start : 0;
	for (let i = 0; i < bytes.length * 8 && node < this.nodeCount; i++)
		node = this.record(node, (bytes[i >> 3] >> (7 - (i & 7))) & 1);
	// node_count: no data, above: pointer into the data section
	if (node <= this.nodeCount)
		return null;
	return this.decode(this.dataStart + node - this.nodeCount - 16, this.dataStart).value;
}

static ipv6Bytes(ip: string): number[] {
	// Embedded IPv4 (::ffff:1.2.3.4) as two groups
	const v4 = ip.match(/(\d+\.\d+\.\d+\.\d+)$/);
	if (v4) {
		const p = v4[1].split(".").map(Number);
		ip = ip.slice(0, -v4[1].length) + ((p[0] << 8) | p[1]).toString(16) + ":" + ((p[2] << 8) | p[3]).toString(16);
	}
	const [head, tail] = ip.split("::");
	const h = head ? head.split(":") : [];
	const t = tail !== undefined && tail != "" ? tail.split(":") : [];
	const groups = tail === undefined ? h : [...h, ...Array(8 - h.length - t.length).fill("0"), ...t];
	return groups.flatMap((g) => { const v = parseInt(g, 16); return [v >> 8, v & 0xff]; });
}

// Value at offset: { value, offset after it }. base: start the pointers are relative to
decode(offset: number, base: number): { value:any, offset:number } {
	const b = this.buf;
	const ctrl = b[offset++];
	let type = ctrl >> 5;
	if (type == 1) {
		const ss = (ctrl >> 3) & 3, v = ctrl & 7;
		let p: number;
		if (ss == 0)
			p = (v << 8) | b[offset];
		else if (ss == 1)
			p = ((v << 16) | b.readUInt16BE(offset)) + 2048;
		else if (ss == 2)
			p = ((v << 24) | b.readUIntBE(offset, 3)) + 526336;
		else
			p = b.readUInt32BE(offset);
		// The value pointed to, then on after the pointer itself
		return { value:this.decode(base + p, base).value, offset:offset + ss + 1 };
	}
	if (type == 0)
		type = 7 + b[offset++];
	let size = ctrl & 0x1f;
	if (size == 29)
		size = 29 + b[offset++];
	else if (size == 30) {
		size = 285 + b.readUInt16BE(offset);
		offset += 2;
	} else if (size == 31) {
		size = 65821 + b.readUIntBE(offset, 3);
		offset += 3;
	}
	switch (type) {
		case 2:
			return { value:b.toString("utf8", offset, offset + size), offset:offset + size };
		case 3:
			return { value:b.readDoubleBE(offset), offset:offset + 8 };
		case 4:
			return { value:b.subarray(offset, offset + size), offset:offset + size };
		case 5:
		case 6:
			return { value:size == 0 ? 0 : b.readUIntBE(offset, size), offset:offset + size };
		case 8:
			return { value:size == 0 ? 0 : size == 4 ? b.readInt32BE(offset) : b.readUIntBE(offset, size), offset:offset + size };
		case 9:
		case 10: {
			let v = 0n;
			for (let i = 0; i < size; i++)
				v = (v << 8n) | BigInt(b[offset + i]);
			return { value:v, offset:offset + size };
		}
		case 7: {
			const map = {};
			for (let i = 0; i < size; i++) {
				const k = this.decode(offset, base);
				const v = this.decode(k.offset, base);
				map[k.value] = v.value;
				offset = v.offset;
			}
			return { value:map, offset };
		}
		case 11: {
			const array: any[] = [];
			for (let i = 0; i < size; i++) {
				const v = this.decode(offset, base);
				array.push(v.value);
				offset = v.offset;
			}
			return { value:array, offset };
		}
		case 14:
			return { value:size != 0, offset };
		case 15:
			return { value:b.readFloatBE(offset), offset:offset + 4 };
		default:
			return { value:null, offset:offset + size };
	}
}

}
