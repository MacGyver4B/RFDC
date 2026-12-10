; RFDC v9 - C64-Seite - Deepclean (gemeinsamer Baustein)
; Laedt drive/deepclean.a65 (dc.bin, im Programm als dcbin..dcend) und loescht
; Spur dvon..dbis mit Halbspuren, je Spur ein Aufruf (Zeitgrenze 5 s), Fortschritt
; als "*" je Spur, am Ende "GELOESCHT IN x S" (Zeit seit t0).
; Genutzt vom Werkzeug RFDC-DEEPCLEAN (Spur 1-42) und spaeter vom Kopierprogramm
; (eigene Spurgrenzen, eigener Ablauf drumherum).
; Braucht drv.inc, zahl.inc und aus dem Programm - prt, pnum8, zeit, pzeit, t0, d0,
; pbuf (4 Bytes). Carry = Laufwerk haengt.

deep    jsr prt
        .byt "LOESCHE SPUR ", 0
        lda dvon
        jsr pnum8
        jsr prt
        .byt "-", 0
        lda dbis
        jsr pnum8
        jsr prt
        .byt " MIT HALBSPUREN ...", 13, 0
        lda #<dcbin
        sta src
        lda #>dcbin
        sta src+1
        lda #<$0300
        sta dad
        lda #>$0300
        sta dad+1
        lda #<(dcend-dcbin)
        sta dlen
        lda #>(dcend-dcbin)
        sta dlen+1
        jsr mw
        lda dvon
        sta dtr
dp1     lda dtr                 ; hs = 2 * Spur, anz = 2 (Spur 42 nur 1)
        asl
        sta pbuf
        ldx #2
        lda dtr
        cmp dbis
        bne dp2
        dex
dp2     stx pbuf+1
        ldx #0                  ; erst
        lda dtr
        cmp dvon
        bne dp3
        inx
dp3     stx pbuf+2
        ldx #0                  ; letzt
        lda dtr
        cmp dbis
        bne dp4
        inx
dp4     stx pbuf+3
        lda #<pbuf
        sta src
        lda #>pbuf
        sta src+1
        lda #<$0600
        sta dad
        lda #>$0600
        sta dad+1
        lda #4
        sta dlen
        lda #0
        sta dlen+1
        jsr mw
        lda #<$0300
        sta dad
        lda #>$0300
        sta dad+1
        jsr me
        lda #5
        jsr warte
        bcs dp9
        lda #"*"                ; Fortschritt je Spur
        jsr CHROUT
        lda dtr
        cmp dbis
        beq dp5
        inc dtr
        jmp dp1
dp5
        lda #13
        jsr CHROUT
        jsr zeit
        sec
        sbc t0
        sta d0
        txa
        sbc t0+1
        sta d0+1
        jsr prt
        .byt "GELOESCHT IN ", 0
        jsr pzeit
        jsr prt
        .byt " S", 13, 0
        clc
dp9     rts

dvon    .byt 1                  ; erste Spur
dbis    .byt 42                 ; letzte Spur (die halbe Spur dahinter entfaellt)
dtr     .byt 0
