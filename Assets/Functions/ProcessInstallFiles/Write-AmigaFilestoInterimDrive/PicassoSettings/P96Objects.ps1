
# Mode Info Flags (GMF_* from settings.h)
$global:P96_GMF = [PSCustomObject]@{
    DOUBLECLOCK    = 0x01
    INTERLACE      = 0x02
    DOUBLESCAN     = 0x04
    HPOLARITY      = 0x08
    VPOLARITY      = 0x10
    COMPATVIDEO    = 0x20
    DOUBLEVERTICAL = 0x40
    ALWAYSBORDER   = 0x80
}

# Resolution Flags (P96F_* from settings.h)
$global:P96_RES_FLAGS = [PSCustomObject]@{
    FAMILY   = 0x0001
    PUBLIC   = 0x0002
    MONITOOL = 0x0004
    CHECKME  = 0x8000
}

# Monitor Flags (MIF_* from settings.h)
$global:P96_MIF = [PSCustomObject]@{
    DPMS_StandBy   = 0x0001
    DPMS_Suspend   = 0x0002
    DPMS_ActiveOff = 0x0004
    NoInterlace    = 0x0008
}