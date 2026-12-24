using System;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.Text.RegularExpressions;

internal sealed class GlimmerArt
{
    const int Unit = 8;
    static readonly string[] Keys = {"quest","interact","herb","ore","treasure","loot","fish","mail"};
    static readonly string[] Labels = {"Quest","Interact","Herb","Ore","Treasure","Loot","Fishing","Mail"};

    static Color C(string html) { return ColorTranslator.FromHtml(html); }
    static GraphicsPath PathFrom(string path)
    {
        var p = new GraphicsPath(); var t = Regex.Matches(path, @"[MLCZ]|-?\d+(?:\.\d+)?"); int i = 0;
        Func<float> next = () => float.Parse(t[i++].Value, CultureInfo.InvariantCulture);
        PointF current = new PointF(), start = new PointF();
        while(i < t.Count)
        {
            string op = t[i++].Value;
            if(op == "M") { p.StartFigure(); current = new PointF(next(),next()); start=current; }
            else if(op=="L") { var end=new PointF(next(),next()); p.AddLine(current,end); current=end; }
            else if(op=="C") { var a=new PointF(next(),next()); var b=new PointF(next(),next()); var end=new PointF(next(),next()); p.AddBezier(current,a,b,end); current=end; }
            else if(op=="Z") {p.CloseFigure(); current=start;}
            else throw new FormatException(path);
        }
        return p;
    }
    static void Shape(Graphics g,string path,string fill,string stroke=null,float width=1)
    {
        using(var p=PathFrom(path))
        {
            if (fill!=null) using(var b=new SolidBrush(C(fill))) g.FillPath(b,p);
            if(stroke!=null) using(var pen=new Pen(C(stroke),width)) {
                pen.LineJoin=LineJoin.Round; pen.StartCap=LineCap.Round; pen.EndCap=LineCap.Round; g.DrawPath(pen,p);
            }
        }
    }
    static void Line(Graphics g,string p,string color,float width)
    { Shape(g,p,null,color,width); }
    static Bitmap Glyph(string k)
    {
        var image=new Bitmap(64*Unit,64*Unit,PixelFormat.Format32bppArgb);
        using(var g=Graphics.FromImage(image))
        {
            g.SmoothingMode=SmoothingMode.AntiAlias; g.ScaleTransform(Unit,Unit);
            switch(k) {
                case "quest":
                    Shape(g,"M 29 4 L 41 6 L 36 36 L 29 40 L 25 34 L 23 11 Z","#EAB255","#332C27",3.6f);
                    Shape(g,"M 29 6 L 36 7 L 31 34 L 29 37 L 26 32 Z","#FFEBA1");
                    Shape(g,"M 29 43 L 36 48 L 35 55 L 29 60 L 22 55 L 22 49 Z","#EBC16C","#332C27",3.4f);
                    Shape(g,"M 29 46 L 33 49 L 28 55 L 25 53 L 25 50 Z","#FFF1B3");
                    break;
                case "interact":
                    Shape(g,"M 20 37 L 19 13 C 19 9 24 8 25 13 L 27 29 L 26 8 C 26 4 32 4 33 8 L 35 28 L 34 11 C 34 7 40 8 41 12 L 43 29 L 42 19 C 42 15 48 15 49 20 L 51 36 C 52 44 48 48 45 53 L 45 56 L 29 58 L 25 54 C 22 50 16 45 13 40 L 8 31 C 7 27 11 24 15 28 Z","#DFCEA7","#303334",3.4f);
                    Shape(g,"M 15 30 L 22 38 C 26 34 29 35 32 37 C 28 37 26 39 25 42 L 23 44 Z","#F7E9CA");
                    Shape(g,"M 44 51 L 43 55 L 30 56 L 26 51 C 32 53 36 53 44 51 Z","#A59071");
                    Line(g,"M 22 14 L 23 29","#FFF3D2",1.5f);
                    Line(g,"M 29 9 L 31 26","#FFF3D2",1.5f);
                    Line(g,"M 37 12 L 39 26","#FFF3D2",1.3f);
                    Line(g,"M 30 44 C 33 40 38 39 43 39","#AA967B",1.7f);
                    break;
                case "herb":
                    Shape(g,"M 12 54 L 18 46 C 12 42 9 34 10 25 C 19 25 25 28 28 35 C 27 24 31 13 51 7 C 53 26 46 39 32 43 L 23 46 L 17 57 Z","#809E72","#293830",3.3f);
                    Shape(g,"M 49 10 C 42 13 34 18 31 26 C 29 31 30 34 29 37 C 35 29 43 22 49 10 Z","#DBE7A3");
                    Shape(g,"M 12 28 C 13 34 16 38 21 41 L 24 42 C 22 36 17 30 12 28 Z","#BCCD8B");
                    Line(g,"M 15 54 C 21 44 29 36 36 30 L 43 21","#E1EAB1",1.9f);
                    Line(g,"M 22 44 C 19 39 17 36 14 33","#667F61",1.5f);
                    break;
                case "ore":
                    Shape(g,"M 7 35 L 11 27 L 19 30 L 24 45 L 23 54 L 14 51 Z","#799DA6","#273940",3);
                    Shape(g,"M 11 30 L 17 32 L 21 45 L 16 41 Z","#C4DBD7");
                    Shape(g,"M 18 24 L 28 5 L 40 20 L 37 43 L 29 57 L 21 49 Z","#86AFC1","#263842",3.4f);
                    Shape(g,"M 28 8 L 28 25 L 21 26 L 20 24 Z","#E2EEEC");
                    Shape(g,"M 29 9 L 37 21 L 29 27 Z","#C2DAE1");
                    Shape(g,"M 36 24 L 34 42 L 29 52 L 29 28 Z","#5E879C");
                    Line(g,"M 21 27 L 28 29 L 28 48","#C4DEE1",1.6f);
                    Shape(g,"M 35 37 L 48 24 L 54 29 L 52 43 L 37 56 L 30 56 Z","#82A7B7","#283940",2.9f);
                    Shape(g,"M 48 26 L 51 29 L 46 36 L 38 39 Z","#DCEAE7");
                    Line(g,"M 46 38 L 35 52","#B7D6D9",1.6f);
                    break;
                case "treasure":
                    Shape(g,"M 8 30 C 8 21 12 15 19 14 L 43 11 C 50 10 55 17 55 23 L 55 46 L 45 52 L 10 50 Z","#9B6842","#342A27",3.5f);
                    Shape(g,"M 10 30 C 10 22 13 17 18 16 L 41 13 C 38 16 37 22 38 29 Z","#D8B068");
                    Shape(g,"M 43 14 C 49 13 52 19 53 25 L 43 29 C 42 22 41 19 43 14 Z","#AD804C");
                    Shape(g,"M 11 34 L 43 34 L 44 48 L 12 47 Z","#BD8A55");
                    Shape(g,"M 45 33 L 53 29 L 53 44 L 46 48 Z","#815D43");
                    Line(g,"M 10 32 L 42 32 L 54 27","#3A312D",2.7f);
                    Line(g,"M 17 18 C 15 22 15 26 15 29 M 16 35 L 17 46 M 37 15 C 34 18 33 23 34 29 M 36 35 L 37 47","#F1CD83",2.8f);
                    Shape(g,"M 23 28 L 30 28 L 30 37 L 26 40 L 23 37 Z","#F6D58D","#584631",1.8f);
                    Line(g,"M 26 31 L 26 34","#594633",1.6f);
                    break;
                case "loot":
                    Shape(g,"M 20 10 L 27 12 L 32 7 L 36 12 L 44 10 C 44 15 40 20 37 23 C 40 26 48 32 50 40 C 54 53 44 57 32 57 C 19 57 11 53 13 43 C 14 34 21 28 26 23 C 23 19 21 15 20 10 Z","#B398A5","#392F39",3.4f);
                    Shape(g,"M 17 41 C 19 33 24 28 30 25 C 27 31 25 35 26 43 C 27 47 29 51 32 54 C 21 54 15 50 17 41 Z","#D6BDCA");
                    Shape(g,"M 33 29 C 39 31 43 36 45 41 C 44 37 41 36 39 35 Z","#D7BDCA");
                    Shape(g,"M 24 21 L 38 19 L 40 23 L 26 25 Z","#E9C077","#534336",1.7f);
                    Line(g,"M 38 22 C 43 23 42 28 45 29","#E6BA79",2.2f);
                    Line(g,"M 24 13 L 28 19 M 34 13 L 33 18","#E1CAD3",1.8f);
                    break;
                case "fish":
                    Line(g,"M 32 10 C 31 5 34 3 38 5 C 41 7 39 10 37 11","#293D42",3.3f);
                    Line(g,"M 32 10 C 32 6 34 5 37 6","#D5DDD3",1.6f);
                    Shape(g,"M 28 12 L 35 11 L 35 29 L 29 33 Z","#7FBECD","#293B41",3);
                    Shape(g,"M 31 24 C 37 24 44 30 44 38 C 44 47 37 50 31 51 C 23 50 18 45 18 39 C 18 33 25 25 31 24 Z","#75A6B4","#2B3C41",3.2f);
                    Shape(g,"M 20 38 C 21 31 28 27 32 26 C 36 26 40 30 42 35 C 36 38 29 40 20 38 Z","#DBE4D8");
                    Shape(g,"M 21 41 C 28 43 36 41 42 38 C 41 43 37 48 31 49 C 25 48 22 45 21 41 Z","#6095A4");
                    Line(g,"M 23 35 C 25 31 27 30 29 29","#FFF1CF",2);
                    Line(g,"M 27 53 C 20 54 15 53 11 51 M 36 53 C 42 53 47 51 50 49","#98C4C9",2.6f);
                    break;
                case "mail":
                    Shape(g,"M 5 18 L 54 11 L 59 46 L 10 53 Z","#CFAB76","#382D29",3.5f);
                    Shape(g,"M 7 21 L 27 34 L 11 49 Z","#E7C892");
                    Shape(g,"M 11 51 L 30 31 L 57 45 Z","#F0D8A4");
                    Line(g,"M 11 50 L 29 32 M 37 31 L 57 45","#896243",2.3f);
                    Shape(g,"M 7 20 L 53 13 L 35 36 L 30 37 Z","#FAE8B9");
                    Line(g,"M 7 20 L 30 37 L 35 36 L 53 13","#594032",2.8f);
                    Line(g,"M 13 20 L 45 15.5","#FFF7D8",2.2f);
                    Shape(g,"M 25 35 C 24 31 27 27 32 27 C 37 26 41 30 40 35 C 41 39 37 42 33 41 C 28 43 24 39 25 35 Z","#B3483F","#542E29",2.3f);
                    Line(g,"M 28 35 C 28 32 30 30 33 30","#EE8B68",2.4f);
                    break;
            }
        }
        return image;
    }
    // Explicit area averaging in premultiplied space preserves soft transparent edges.
    static Bitmap Reduce(Bitmap src,int size)
    {
        var dst=new Bitmap(size,size,PixelFormat.Format32bppArgb);
        var area=new Rectangle(0,0,src.Width,src.Height);
        if(src.Width == src.Height && src.Width % size == 0)
        {
            int block = src.Width / size;
            int count = block * block;
            for(int y=0;y<size;y++) for(int x=0;x<size;x++) {
                int a=0,r=0,g=0,b=0;
                for(int j=0;j<block;j++) for(int i=0;i<block;i++){
                    Color px=src.GetPixel(x*block+i,y*block+j);
                    a+=px.A; r+=px.R*px.A; g+=px.G*px.A; b+=px.B*px.A;
                }
                if(a>0) dst.SetPixel(x,y,Color.FromArgb((a+count/2)/count,r/a,g/a,b/a));
            }
        } else using(var g=Graphics.FromImage(dst)){
            g.InterpolationMode=InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode=PixelOffsetMode.HighQuality;
            g.DrawImage(src,new Rectangle(0,0,size,size),area,GraphicsUnit.Pixel);
        }
        return dst;
    }
    static void Framed(Bitmap glyph,string art,string key,bool gem)
    {
        using(var canvas=new Bitmap(512,512,PixelFormat.Format32bppArgb))
        using(var rim=new GraphicsPath()) {
            if(gem) {
                rim.AddPolygon(new PointF[]{new PointF(32,2),new PointF(50,12),new PointF(61,32),
                    new PointF(50,52),new PointF(32,62),new PointF(14,52),new PointF(3,32),new PointF(14,12)});
            } else rim.AddEllipse(4,4,56,56);
            using(var g=Graphics.FromImage(canvas))
            using(var edge=new Pen(C("#161925"),4))
            using(var gold=new LinearGradientBrush(new Rectangle(0,0,64,64),C(gem?"#E2FBFF":"#FFF1AE"),C(gem?"#6498DB":"#BC7834"),90))
            using(var trim=new Pen(gold,1.9f))
            using(var ground=new LinearGradientBrush(new Rectangle(0,0,64,64),C(gem?"#59447F":"#325952"),C(gem?"#16132E":"#081B20"),90)){
                g.SmoothingMode=SmoothingMode.AntiAlias;
                g.ScaleTransform(Unit,Unit);
                edge.LineJoin=trim.LineJoin=LineJoin.Round;
                g.DrawPath(edge,rim);
                g.FillPath(ground,rim);
                g.DrawPath(trim,rim);
                g.InterpolationMode=InterpolationMode.HighQualityBicubic;
                int inset=gem?10:9;
                g.DrawImage(glyph,new Rectangle(inset,inset,64-2*inset,64-2*inset));
            }
            using(var icon=Reduce(canvas,128))
                Tga(icon,Path.Combine(art,key+(gem?"-gem":"-badge")+".tga"));
        }
    }
    static void Tga(Bitmap src,string output)
    {
        // True-color BGRA, with 8 alpha bits and the lower-left origin expected by WoW.
        using(var f=File.Create(output)) using(var w=new BinaryWriter(f)) {
            w.Write(new byte[]{0,0,2,0,0,0,0,0,0,0,0,0});
            w.Write((ushort)src.Width); w.Write((ushort)src.Height);
            w.Write((byte)32); w.Write((byte)8);
            for(int y=src.Height-1;y>=0;y--)for(int x=0;x<src.Width;x++) {
                var px=src.GetPixel(x,y); w.Write(px.B); w.Write(px.G); w.Write(px.R); w.Write(px.A);
            }
        }
    }
    static void CenterText(Graphics g,string text,Font font,Brush brush,float x,float y)
    {
        using(var align=new StringFormat()){ align.Alignment=StringAlignment.Center;align.LineAlignment=StringAlignment.Center;
            g.DrawString(text,font,brush,new PointF(x,y),align); }
    }
    public static void Main(string[] args)
    {
        string art=Path.GetFullPath(args[0]),sheet=Path.GetFullPath(args[1]);
        Directory.CreateDirectory(art);
        const int W=1000,H=292;
        using(var plate=new Bitmap(W,H,PixelFormat.Format32bppArgb))
        using(var g=Graphics.FromImage(plate))
        using(var background=new LinearGradientBrush(new Rectangle(0,0,W,H),C("#25342F"),C("#152020"),90))
        using(var gold=new SolidBrush(C("#D5BD85")))
        using(var cream=new SolidBrush(C("#F4EBDD")))
        using(var caption=new SolidBrush(C("#D6DDD1")))
        using(var line=new Pen(C("#596153"),1))
        using(var corner=new Pen(C("#A48E62"),2))
        using(var title=new Font("Constantia",44,FontStyle.Regular,GraphicsUnit.Pixel))
        using(var label=new Font("Segoe UI",18,FontStyle.Regular,GraphicsUnit.Pixel))
        using(var sub=new Font("Segoe UI",11,FontStyle.Bold,GraphicsUnit.Pixel))
        {
            g.SmoothingMode=SmoothingMode.AntiAlias; g.TextRenderingHint=System.Drawing.Text.TextRenderingHint.AntiAliasGridFit;
            g.FillRectangle(background,0,0,W,H); g.DrawRectangle(line,11,11,W-23,H-23);
            foreach(int x in new[]{11,W-12}) foreach(int y in new[]{11,H-12})
            {int a=(x==11?1:-1),b=(y==11?1:-1);g.DrawLine(corner,x,y,x+16*a,y);g.DrawLine(corner,x,y,x,y+16*b);}
            CenterText(g,"W O R L D   O B J E C T   M A R K E R S",sub,gold,W/2,40);
            CenterText(g,"Forever Glimmer",title,cream,W/2,83);
            g.DrawLine(line,56,121,478,121); g.DrawLine(line,522,121,W-56,121);
            g.FillPolygon(gold,new[]{new Point(500,117),new Point(505,121),new Point(500,125),new Point(495,121)});
            for(int i=0;i<Keys.Length;i++)
            {
                int x=94+116*i;
                using(var hi=Glyph(Keys[i])) using(var icon=Reduce(hi,128)) using(var show=Reduce(hi,66)) {
                    Tga(icon,Path.Combine(art,Keys[i]+".tga"));
                    Framed(hi,art,Keys[i],false);
                    Framed(hi,art,Keys[i],true);
                    g.DrawImageUnscaled(show,x-33,149);
                }
                CenterText(g,Labels[i],label,caption,x,237);
            }
            plate.Save(sheet,ImageFormat.Png);
        }
    }
}
