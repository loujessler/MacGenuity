// Exercise the site's actual handlers offline. No browser, external URL or clipboard is opened.
import Foundation
import JavaScriptCore

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
    .deletingLastPathComponent().deletingLastPathComponent()
let html = try String(contentsOf: root.appendingPathComponent("docs/index.html"), encoding: .utf8)
let source = html.components(separatedBy: "<script>")[1].components(separatedBy: "</script>")[0]
let data = try Data(contentsOf: root.appendingPathComponent("MacGenuity/Resources/donations.json"))
let donations = try JSONSerialization.jsonObject(with: data)
let context = JSContext()!
context.setObject(donations, forKeyedSubscript: "donations" as NSString)
context.exceptionHandler = { _, error in fatalError(error?.toString() ?? "JavaScript error") }
context.evaluateScript("""
    function element() {
        return { children: [], appendChild(child) { this.children.push(child); } };
    }
    const page = element(), opened = [], copied = [];
    const document = { createElement: element, getElementById() { return page; } };
    const window = { location: {}, open(url) { opened.push(url); } };
    const navigator = { clipboard: { writeText(s) { copied.push(s); } } };
    function setTimeout(callback) { callback(); }
    function fetch() {
        return { value: { ok: true, json() { return donations; } },
                 then(callback) { this.value = callback(this.value); return this; },
                 catch() { return this; } };
    }
    """)
context.evaluateScript(source)
let result = context.evaluateScript("""
    const rows = page.children.slice(0, 3).map(card => card.children[1].children);
    for (const row of rows) {
        row.find(b => b.innerText === 'Explorer').onclick();
        row.find(b => b.innerText === 'Copy').onclick();
    }
    rows[2].find(b => b.innerText === 'Wallet').onclick();
    rows[0].length === 3 && rows[1].length === 3 &&
        opened.length === 3 && opened[0] === 'https://polygonscan.com/address/' + donations.usdt_polygon &&
        opened[1] === 'https://tronscan.org/#/address/' + donations.usdt_trc20 &&
        opened[2] === 'https://www.blockchain.com/btc/address/' + donations.btc &&
        window.location.href === 'bitcoin:' + donations.btc &&
        JSON.stringify(copied) === JSON.stringify([donations.usdt_polygon, donations.usdt_trc20, donations.btc])
    """)
precondition(result?.toBool() == true)
print("Website explorer, wallet and copy actions passed offline")
