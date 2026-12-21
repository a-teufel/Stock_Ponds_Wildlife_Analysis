"""Overlay only the previously embedded panel-letter blocks on the original site JPGs."""
from pathlib import Path
from PIL import Image
from reportlab.pdfgen import canvas
from reportlab.lib.colors import black, white
from reportlab.pdfbase.pdfmetrics import stringWidth

root=Path(__file__).resolve().parent / 'site_panel_sources'
outdir=Path(__file__).resolve().parent.parent / 'figures'
outdir.mkdir(parents=True, exist_ok=True)

# Bounding boxes (left, top, right, bottom) are within the original black
# letter boxes; the original JPEGs and their photographic content are preserved.
panels=[
 ('figure_2_periurban_site.jpg','figure_1B_periurban_labeled.pdf',
  [(2,2,46,43,'B1'),(706,2,746,43,'B2'),(706,178,746,220,'B3'),(706,353,746,394,'B4')],26),
 ('figure_3_rural_site.jpg','figure_1C_rural_labeled.pdf',
  [(4,3,68,64,'C1'),(677,3,733,64,'C2'),(677,301,733,353,'C3'),(677,599,733,654,'C4')],40)
]
for original,out,labels,fs in panels:
    w,h=Image.open(root/original).size
    c=canvas.Canvas(str(outdir/out),pagesize=(w,h),pageCompression=1)
    c.drawImage(str(root/original),0,0,width=w,height=h)
    for x0,y0,x1,y1,label in labels:
        c.setFillColor(black)
        c.rect(x0,h-y1,x1-x0,y1-y0,stroke=0,fill=1)
        c.setFillColor(white)
        c.setFont('Helvetica-Bold',fs)
        c.drawString((x0+x1-stringWidth(label,'Helvetica-Bold',fs))/2,
                     h-(y0+y1)/2-fs*.34,label)
    c.save()
