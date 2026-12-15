package io.github.kisara115522.diverelay;

/** Run with assertions enabled. No network or installed viewer required. */
public final class RemoteLoginTest {
    public static void main(String[] args) {
        String origin="https://studio.tail123.ts.net:8443";
        assert "vnc://studio.tail123.ts.net:5900".equals(RemoteLogin.viewerAddress(origin,true));
        assert RemoteLogin.viewerAddress(origin,false)==null;
        assert "studio.tail123.ts.net".equals(RemoteLogin.host(origin,null));
        for(String bad:new String[]{
            "http://studio.tail123.ts.net:8443","https://127.0.0.1:8443",
            "https://user@studio.tail123.ts.net:8443","https://studio.tail123.ts.net:8443/#secret",
            "https://studio.tail123.ts.net:8443?x=1","https://studio.tail123.ts.net.attacker.example:8443",
            "https://foo.bar.baz.ts.net:8443","https://a.tail.ts.net:590000",
            "https://studio.tail123.ts.net:443","https://.tail123.ts.net:8443",
            "https://fake:bad@studio.tail123.ts.net:8443","https://studio.tail123.ts.net:8443/stream"
        }) assert RemoteLogin.viewerAddress(bad,true)==null : bad;

        var r=new RemoteLogin.ReturnCheck();
        r.background();
        assert !r.consume(origin);
        r.opening(origin);
        assert !r.consume(origin);
        r.opening(origin);r.background();
        assert r.consume(origin);
        assert !r.consume(origin);
        r.opening(origin);r.background();
        assert !r.consume("https://other.tail123.ts.net:8443");
        r.opening(origin);r.cancel();r.background();
        assert !r.consume(origin);
        System.out.println("PASS private host validation, no credentials, explicit single-use return");
    }
}
