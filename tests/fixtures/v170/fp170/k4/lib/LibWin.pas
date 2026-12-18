unit LibWin;

{ FP170 K4 fixture, library side: stands in for Winapi.Windows -- it declares TVerInfo, which a project unit
  (Eur, standing in for EurekaLog's ESysInfo) declares again. }

interface

type
  TVerInfo = record
    dwBuild: Cardinal;
  end;

implementation

end.