import Foundation
import Testing
import WebReadify

@Test func weChatPreservesArticleLayoutAndExportsMarkdown() async throws {
    let page = """
    <h1 id="activity-name">Article title</h1>
    <div id="js_content" style="visibility:hidden; opacity:0">
      <section style="display:flex;gap:6px">
        <img data-src="/photo.jpg" alt="Photo">
        <section style="text-align:center"><span style="font-size:13px">An aside</span></section>
      </section>
      <svg viewBox="0 0 10 10"><circle cx="5" cy="5" r="4" fill="#abc"/></svg>
      <p style="display:none">Hidden text</p>
      <mp-common-mpaudio name="Recording"></mp-common-mpaudio>
    </div>
    <footer>Page footer</footer>
    """
    let url = try #require(URL(string: "https://mp.weixin.qq.com/s/test"))
    let doc = try await WebReadify().convert(html: page, url: url)
    let html = try #require(doc.cleanHTML)
    #expect(doc.preferredFormat == .cleanHTML)
    #expect(html.contains("display:flex;gap:6px"))
    #expect(html.contains("text-align:center"))
    #expect(html.contains("font-size:13px"))
    #expect(html.contains("<circle"))
    #expect(html.contains("https://mp.weixin.qq.com/photo.jpg"))
    #expect(!html.contains("visibility:hidden"))
    #expect(!html.contains("Hidden text"))
    #expect(!html.contains("Page footer"))
    #expect(!html.contains("<figcaption"))
    #expect(doc.markdown.contains("An aside"))
    #expect(doc.markdown.contains("Recording"))
}
