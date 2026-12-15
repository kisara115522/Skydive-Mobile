/** Resolve monitor descriptors from the current session. Never guess a split. */
export function dimensions(rows) {
    if (!Array.isArray(rows) || !rows.length || rows.length>8) return null;
    let width=0,height=0;
    for (const row of rows) {
        if (!Array.isArray(row) || row.length!==4 || !row.every(Number.isSafeInteger)) return null;
        const [x,y,w,h]=row;
        if(x<0 || y<0 || w<1 || h<1 || x+w>65535 || y+h>65535)return null;
        width=Math.max(width,x+w); height=Math.max(height,y+h);
    }
    if (!rows.some(r=>r[0]===0) || !rows.some(r=>r[1]===0))return null;
    return {width,height};
}

export function monitors(host,remote,width,height) {
    const hostSize=dimensions(host), remoteSize=dimensions(remote);
    if(remoteSize && remote.length>1 && remoteSize.width===width && remoteSize.height===height) {
        // RFB ExtendedDesktopSize supplies the framebuffer's actual screens.
        const first=hostSize ? remote.find(r=>r.every((n,i)=>n===host[0][i])) : null;
        return first ? [first,...remote.filter(r=>r!==first)] : remote;
    }
    // Apple may expose a single composite. Only use the Mac's own active
    // display list if the complete layout matches the current framebuffer.
    if(hostSize && host.length>1 && hostSize.width===width && hostSize.height===height)return host;
    return [];
}
