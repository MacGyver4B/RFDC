; RFDC v9 - C64-Seite - Verkehr mit dem Laufwerk (Geraet fdev, Befehlskanal 15)
; Baustein fuer RFDC und die Tests. Nur Kernal-Routinen, kein BASIC.
;
;   dopen            Befehlskanal oeffnen (Carry = Laufwerk fehlt)
;   dclose           schliessen
;   mw               zp (src) -> Laufwerk ab dad, dlen Bytes, in Stuecken zu 32 (M-W)
;   me               M-E auf dad
;   mr               dlen (1..255) Bytes ab dad -> zp (src)
;   warte            Ende eines Moduls abwarten - Modul haelt DATA low, solange es laeuft
;                    A = Zeitgrenze in Sekunden. Carry = Fehler, A = 1 nicht gestartet, 2 Zeit um
;   dcmd             DOS-Befehl (Text nach dem jsr, 0-Ende) senden, Status lesen -> dst (Zahl)
;   dsend            DOS-Befehl aus cbuf (cblen Bytes) senden, Status lesen -> dst

SETLFS  = $ffba
SETNAM  = $ffbd
OPEN    = $ffc0
CLOSE   = $ffc3
CHKIN   = $ffc6
CHKOUT  = $ffc9
CLRCHN  = $ffcc
CHRIN   = $ffcf
CHROUT  = $ffd2
GETIN   = $ffe4
READST  = $ffb7
JIFFY   = $a2                   ; niederwertiges Byte der Uhr (60 Hz)
CI2PRA  = $dd00                 ; Bit 7 = DATA (0 = low)

src     = $fb                   ; Zeiger (2 Bytes)

dopen   lda #15
        ldx fdev
        ldy #15
        jsr SETLFS
        lda #0
        jsr SETNAM
        jsr OPEN
        ldx #15
        jsr CHKOUT
        php
        jsr CLRCHN
        plp
        bcs do9
        jsr READST
        and #$80                ; Geraet nicht vorhanden
        beq do8
do9     sec
        rts
do8     clc
        rts

dclose  lda #15
        jmp CLOSE

; --- M-W in Stuecken zu 32 Bytes
mw      lda dlen
        ora dlen+1
        bne mw1
        rts
mw1     lda dlen+1              ; Stueck = min(32, dlen)
        bne mw2
        lda dlen
        cmp #32
        bcc mw3
mw2     lda #32
mw3     sta dn
        ldx #15
        jsr CHKOUT
        lda #"M"
        jsr CHROUT
        lda #"-"
        jsr CHROUT
        lda #"W"
        jsr CHROUT
        lda dad
        jsr CHROUT
        lda dad+1
        jsr CHROUT
        lda dn
        jsr CHROUT
        ldy #0
mw4     lda (src),y
        jsr CHROUT
        iny
        cpy dn
        bne mw4
        jsr CLRCHN
        lda src                 ; weiterzaehlen
        clc
        adc dn
        sta src
        bcc mw5
        inc src+1
mw5     lda dad
        clc
        adc dn
        sta dad
        bcc mw6
        inc dad+1
mw6     lda dlen
        sec
        sbc dn
        sta dlen
        bcs mw
        dec dlen+1
        jmp mw

; --- M-E
me      ldx #15
        jsr CHKOUT
        lda #"M"
        jsr CHROUT
        lda #"-"
        jsr CHROUT
        lda #"E"
        jsr CHROUT
        lda dad
        jsr CHROUT
        lda dad+1
        jsr CHROUT
        jmp CLRCHN

; --- M-R, dlen Bytes (1..255) nach (src)
mr      ldx #15
        jsr CHKOUT
        lda #"M"
        jsr CHROUT
        lda #"-"
        jsr CHROUT
        lda #"R"
        jsr CHROUT
        lda dad
        jsr CHROUT
        lda dad+1
        jsr CHROUT
        lda dlen
        jsr CHROUT
        jsr CLRCHN
        ldx #15
        jsr CHKIN
        ldy #0
mr1     jsr CHRIN
        sta (src),y
        iny
        cpy dlen
        bne mr1
        jmp CLRCHN

; --- warten, bis das Modul DATA wieder freigibt
;     erst 5 Jiffies (Ende des Befehlsempfangs), dann muss DATA low sein (bis 30 Jiffies),
;     dann bis DATA high oder Zeitgrenze (A Sekunden)
warte   sta wsek
        lda #60
        sta wjif
        lda JIFFY
        clc
        adc #5
wa1     cmp JIFFY
        bne wa1
        lda JIFFY
        clc
        adc #30
        sta wend
wa2     bit CI2PRA              ; DATA low?
        bpl wa3
        lda JIFFY
        cmp wend
        bne wa2
        lda #1                  ; Modul hat nicht angefangen
        sec
        rts
wa3     lda JIFFY
        sta wend
wa4     bit CI2PRA
        bmi wa9                 ; DATA wieder frei = fertig
        lda JIFFY
        cmp wend
        beq wa4
        sta wend
        dec wjif
        bne wa4
        lda #60
        sta wjif
        dec wsek
        bne wa4
        lda #2
        sec
        rts
wa9     clc
        rts

; --- DOS-Befehl, Text folgt dem jsr (0-Ende)
dcmd    pla
        sta dcp
        pla
        sta dcp+1
        ldy #0
        sty cblen
dc1     inc dcp
        bne dc2
        inc dcp+1
dc2     ldx #0
        lda (dcp,x)
        beq dc3
        ldx cblen
        sta cbuf,x
        inc cblen
        jmp dc1
dc3     lda dcp+1
        pha
        lda dcp
        pha
; --- Befehl aus cbuf senden, Status lesen (dst = Nummer, dsts = Text)
dsend   ldx #15
        jsr CHKOUT
        ldy #0
ds1     cpy cblen
        beq ds2
        lda cbuf,y
        jsr CHROUT
        iny
        jmp ds1
ds2     jsr CLRCHN
; --- Status lesen
dstat   ldx #15
        jsr CHKIN
        ldy #0
dt1     jsr CHRIN
        cmp #13
        beq dt2
        cpy #40
        bcs dt1
        sta dsts,y
        iny
        jmp dt1
dt2     lda #0
        sta dsts,y
        jsr CLRCHN
        lda dsts                ; zwei Ziffern -> dst
        and #$0f
        asl
        sta dst
        asl
        asl
        clc
        adc dst
        sta dst
        lda dsts+1
        and #$0f
        clc
        adc dst
        sta dst
        rts

dcp     = $fd                   ; Zeiger fuer dcmd (2 Bytes)
fdev    .byt 8                  ; Geraet der 1541 (geraete.inc)
dad     .word 0
dlen    .word 0
dn      .byt 0
wsek    .byt 0
wjif    .byt 0
wend    .byt 0
cblen   .byt 0
cbuf    .dsb 48,0
dst     .byt 0
dsts    .dsb 41,0
