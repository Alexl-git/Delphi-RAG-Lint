unit uFormatCut;

interface

procedure Cuts(const AName: string; ACount: Integer);
procedure Raises(const AName: string; ACount: Integer);
procedure Valid(const AName: string; ACount: Integer);
procedure OtherNames(const AName, SHARE_TEXT: string);

implementation

uses
  System.SysUtils, uTexts;

const
  OWN_TEXT = '%s: 100% sure';
  HALF     = '50%';

type
  TOwn = class
    function Format(const AText: string; ACount: Integer): string;
  end;

function TOwn.Format(const AText: string; ACount: Integer): string;
begin
  Result:= AText;
end;

procedure Cuts(const AName: string; ACount: Integer);
var
  Built: TStringBuilder;
  S: string;
begin
  Writeln(Format('100% sure %s', [AName])); // HIT
  Writeln(Format('%s 100%', [AName])); // HIT
  Writeln(Format('% d files', [ACount])); // HIT
  Writeln(Format('%5 s|', [AName])); // HIT
  Writeln(Format('%0:%|%0:s', [AName])); // HIT
  Writeln(Format('100%'#13#10'%s', [AName])); // HIT
  Writeln(Format('100% ' + 'sure %s', [AName])); // HIT
  Writeln(Format(HALF + ', %s', [AName])); // HIT
  Writeln(Format(OWN_TEXT, [AName])); // HIT
  Writeln(Format(SHARE_TEXT, [AName])); // HIT
  Writeln(Format(uTexts.SHARE_TEXT, [AName])); // HIT
  Writeln(Format(RES_SHARE, [ACount])); // HIT
  Writeln(SysUtils.Format('100% sure %s', [AName])); // HIT
  Writeln(System.SysUtils.Format('100% sure %s', [AName])); // HIT
  Writeln(string.Format('100% sure %s', [AName])); // HIT
  Writeln(Format('100% sure %s', [AName], FormatSettings)); // HIT
  FmtStr(S, '100% sure %s', [AName]); // HIT
  Built:= TStringBuilder.Create;
  try
    Built.AppendFormat('100% sure %s', [AName]); // HIT
  finally
    Built.Free;
  end;
  raise EArgumentException.CreateFmt('100% sure %s', [AName]); // HIT
end;

procedure Raises(const AName: string; ACount: Integer);
begin
  Writeln(Format('%q', [AName])); // HIT
  Writeln(Format('LIKE ''%A%'' %s', [AName])); // HIT
  Writeln(Format('%5i', [ACount])); // HIT
end;

procedure Valid(const AName: string; ACount: Integer);
var
  Own: TOwn;
begin
  Writeln(Format('100%% sure %s', [AName]));
  Writeln(Format('%%%s%%', [AName]));
  Writeln(Format('%1:d of %0:-5.1s|', [AName, ACount]));
  Writeln(Format('%*d %.*f %.d %:s', [5, ACount, 2, 1.5, ACount, AName]));
  Writeln(Format('50%' + '% of %s', [AName]));
  Writeln(Format('50%'#37' of %s', [AName]));
  Writeln(Format(GOOD_TEXT, [AName]));
  Own:= TOwn.Create;
  try
    Writeln(Own.Format('100% sure', ACount));
  finally
    Own.Free;
  end;
end;

procedure OtherNames(const AName, SHARE_TEXT: string);
begin
  Writeln(Format(SHARE_TEXT, [AName]));
  Writeln(Format(AName, [1]));
end;

end.