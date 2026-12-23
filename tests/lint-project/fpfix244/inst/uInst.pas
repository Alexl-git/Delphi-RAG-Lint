unit uInst;

interface

type
  TH1 = class
    FV: Integer;
  end;
  TH2 = class
    FV: Integer;
  end;
  TH3 = class
    FV: Integer;
  end;
  TH4 = class
    FV: Integer;
  end;
  TH5 = class
    FV: Integer;
  end;
  TH6 = class
    FV: Integer;
  end;
  TH7 = class
    FV: Integer;
  end;
  TH8 = class
    FV: Integer;
  end;
  TH9 = class
    FV: Integer;
  end;

  TLoneUnstable = class
    FA: TH1;
    FB: TH2;
    FC: TH3;
    FD: TH4;
    FE: TH5;
    FF: TH6;
    FG: TH7;
    FH: TH8;
    FI: TH9;
  end;

  THubUnstable = class
    FA: TH1;
    FB: TH2;
    FC: TH3;
    FD: TH4;
    FE: TH5;
    FF: TH6;
    FG: TH7;
    FH: TH8;
    FI: TH9;
  end;

  TOneUser = class
    FHub: THubUnstable;
  end;

implementation

end.
