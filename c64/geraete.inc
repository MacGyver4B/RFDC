; RFDC v9 - C64-Seite - KFF2 und 1541 finden
;
; Das KFF2 (Firmware ab 2.LE) antwortet auf seine Grundadresse (12-30, Vorgabe 12)
; und zusaetzlich auf die erste Nummer aus 8-11, auf der beim Start kein Geraet
; antwortete. Ein Werkzeug aus dem KFF2-Utility-Menue wird von dieser Nummer
; geladen (FA = $BA).
;
;   gstart   ganz am Anfang aufrufen - merkt sich das Ladegeraet (FA)
;   geraete  sucht KFF2 und 1541, setzt kdev (0 = kein KFF2) und fdev,
;            zeigt beides an. Carry = keine 1541 auf 8-11 gefunden.
;
; KFF2 - "R-I" auf dem Ladegeraet, sonst auf 12; Antwort "00,KFF2,..." = KFF2.
; 1541 - erstes Geraet aus 8-11, das vorhanden ist und nicht als KFF2 antwortet
; (eine echte 1541 meldet auf "R-I" einen Syntaxfehler).

FA      = $ba

gstart  lda FA
        sta glade
        rts

geraete lda #0
        sta kdev
        lda glade               ; Ladegeraet zuerst
        cmp #8
        bcc ge1
        cmp #31
        bcs ge1
        jsr istkff
        bcc ge2
ge1     lda #12
        jsr istkff
        bcs ge3
ge2     lda fdev
        sta kdev
ge3     lda #8                  ; 1541 suchen
        sta gnr
ge4     lda gnr
        jsr istkff
        bcc ge5                 ; KFF2 - weiter
        lda gfehl               ; vorhanden, aber kein KFF2?
        beq ge6
ge5     inc gnr
        lda gnr
        cmp #12
        bcc ge4
        jsr prt
        .byt 18, "KEINE 1541 AUF GERAET 8-11", 146, 13, 0
        sec
        rts
ge6     lda gnr
        sta fdev
        jsr prt
        .byt "1541 AUF GERAET ", 0
        lda fdev
        jsr gzahl
        lda kdev
        beq ge7
        jsr prt
        .byt ", KFF2 AUF ", 0
        lda kdev
        jsr gzahl
ge7     jsr prt
        .byt 13, 0
        clc
        rts

; --- Geraet in A pruefen. Carry clear = KFF2. Sonst gfehl = 1 - nicht
;     vorhanden, gfehl = 0 - vorhanden, aber kein KFF2.
istkff  sta fdev
        lda #0
        sta $90                 ; ST loeschen (alte "nicht vorhanden"-Meldung)
        lda #1
        sta gfehl
        jsr dopen
        bcs ik9
        lda #0
        sta gfehl
        jsr dcmd
        .byt "R-I", 0
        jsr dclose
        ldx #7
ik1     lda dsts,x
        cmp gkff,x
        bne ik8
        dex
        bpl ik1
        clc
        rts
ik8     sec
        rts
ik9     jsr dclose
        sec
        rts

; --- Zahl 0-99 in A ausgeben
gzahl   ldx #"0"-1
gq1     inx
        sec
        sbc #10
        bcs gq1
        adc #10+"0"
        pha
        txa
        cmp #"0"
        beq gq2
        jsr CHROUT
gq2     pla
        jmp CHROUT

gkff    .byt "00,KFF2,"
glade   .byt 0
gnr     .byt 0
gfehl   .byt 0
kdev    .byt 0
