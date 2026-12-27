# Standaardinstellingen van FixLab.
# Niet hier aanpassen: zet je eigen waarden in %LOCALAPPDATA%\FixLab\config.psd1.
# Daar hoef je alleen de sleutels te zetten die je wilt wijzigen, bv. @{ BasePath = 'E:\FixLab' }
@{
    BasePath        = 'D:\FixLab'
    ServerBaseImage = 'D:\FixLab\Base\server-base.vhdx'
    LabPath         = 'D:\FixLab\Labs'
    SwitchName      = 'FixLab-Private'
    DomainName      = 'lab.local'
    SubnetPrefix    = '10.10.10'
    MemoryGB        = 2
    TimeoutMinutes  = 30
    LogDirectory    = ''    # leeg = %LOCALAPPDATA%\FixLab\logs
}
