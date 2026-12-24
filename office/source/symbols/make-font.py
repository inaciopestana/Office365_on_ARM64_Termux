import sys,math
from fontTools import subset
from fontTools.pens.ttGlyphPen import TTGlyphPen
BASE,OUT=sys.argv[1:3]; NAME='Office Symbols ARM64'
o=subset.Options(); o.hinting=False; o.layout_features=[]; o.name_IDs=[0,1,2,3,4,5,6,13,14]; o.notdef_outline=True; o.glyph_names=False; o.drop_tables+=['GPOS','GSUB','GDEF','kern','FFTM','DSIG']
f=subset.load_font(BASE,o); s=subset.Subsetter(o)
ranges=[(0x20,0x7e),(0xa0,0x17f),(0x2010,0x205e),(0x20a0,0x20bf),(0x2100,0x214f),(0x2190,0x23ff),(0x2460,0x24ff),(0x2500,0x27bf),(0x27f0,0x27ff),(0x2900,0x297f),(0x2b00,0x2bff)]
s.populate(unicodes=[u for a,b in ranges for u in range(a,b+1)]); s.subset(f)
# check mark: a stroke of fixed width, centred on the line (ascent 2210, descent 514 of 2048, as in the original font)
def stroke(pts,e):
    def n(a,b):
        d=math.hypot(b[0]-a[0],b[1]-a[1]); return (-(b[1]-a[1])/d*e/2,(b[0]-a[0])/d*e/2)
    a,b,c=pts; n1,n2=n(a,b),n(b,c)
    def cross(p,d,q,g):
        det=d[0]*g[1]-d[1]*g[0]; t=((q[0]-p[0])*g[1]-(q[1]-p[1])*g[0])/det; return (p[0]+d[0]*t,p[1]+d[1]*t)
    d1=(b[0]-a[0],b[1]-a[1]); d2=(c[0]-b[0],c[1]-b[1]); m=lambda p,v,k:(p[0]+v[0]*k,p[1]+v[1]*k)
    top=cross(m(a,n1,1),d1,m(c,n2,1),d2); bottom=cross(m(a,n1,-1),d1,m(c,n2,-1),d2)
    return [m(a,n1,1),top,m(c,n2,1),m(c,n2,-1),bottom,m(a,n1,-1)]
P=stroke([(330,820),(800,350),(1720,1340)],210)
p=TTGlyphPen(None); p.moveTo(tuple(map(round,P[0]))); [p.lineTo(tuple(map(round,q))) for q in P[1:]]; p.closePath(); g=p.glyph()
f['glyf']['check']=g; f.setGlyphOrder(f.getGlyphOrder() if 'check' in f.getGlyphOrder() else f.getGlyphOrder()+['check']); g.recalcBounds(f['glyf']); f['hmtx']['check']=(2048,g.xMin); f['maxp'].numGlyphs=len(f.getGlyphOrder())
for t in f['cmap'].tables:
    if t.isUnicode(): t.cmap[0xE10B]='check'
h,w=f['hhea'],f['OS/2']; h.ascent,h.descent,h.lineGap=2210,-514,0; w.usWinAscent,w.usWinDescent,w.sTypoAscender,w.sTypoDescender,w.sTypoLineGap=2210,514,2210,-514,0; w.recalcUnicodeRanges(f)
lic='\n'.join(str(n) for n in f['name'].names if n.nameID==0)
for n in list(f['name'].names):
    v={1:NAME,2:'Regular',3:NAME+' 1.0',4:NAME,5:'Version 1.0',6:'OfficeSymbolsARM64'}.get(n.nameID)
    if v: n.string=v
f['name'].names=[n for n in f['name'].names if n.nameID in(0,1,2,3,4,5,6,13,14)]
f['name'].setName('Modified subset of DejaVu Sans, with a symbol drawn for the AutoSave button',10,3,1,0x409)
f.save(OUT); print(len(open(OUT,'rb').read()),'bytes',len(f.getGlyphOrder()),'glyphs')
