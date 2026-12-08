unit DLT.T4ds5.UnitMissingLongReceiver;

/// <summary>Twin of run_unit_missing_long_receiver.ps1: rule unit-missing-from-uses must not report a member call whose receiver is longer than the parser records (512 chars): .CsPad after a 12-link chain and after a dot ending the previous line stay silent; a bare CsPad, the range 0..CsMax and a bare CsPad under comments ending in a period are each one finding naming uCsLog (4 in all).</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner Check names). Spawned engine; fixture written in Delphi. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unit_missing_long_receiver.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnitMissingLongReceiverTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1UnitMissingLongReceiverCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common;

const
  IDS: array[0..7] of string = (
    'precondition: the two chained CsPad call refs carry their >512-char receiver',
    'NEG: .CsPad after a > 512-char receiver -> nothing',
    'NEG: CsPad after a dot that ends the previous line -> nothing',
    'NEG: no chained .Replace link is reported (receiver past the cap)',
    'range 0..CsMax -> one finding naming uCsLog',
    'PC: bare CsPad under a // comment ending in a period -> one finding',
    'PC: bare CsPad under { don''t } // done. -> one finding',
    'bare CsPad in the same unit -> one finding naming uCsLog (4 findings in all)');
  RULE = 'unit-missing-from-uses';
  LINK = '    .Replace(''@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@'', ''abcdefghijkl'')';
  LINKS = 12;
  FOUR = 4;

function Chain(pLinks: Integer): string;
begin
  Result:= '';
  for var I: Integer:= 1 to pLinks do
    Result:= Result + LINK + #10;
end;

function Hits(const pOut: TArray<string>; const pPos: string): TArray<string>;
begin
  Result:= TT5.Grep(string.Join(#10, pOut), pPos);
end;

procedure TDLT4ds5UnitMissingLongReceiverTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5missinglongr');
  try
    var Src: string:= Fx.P('src');
    TT5.Put(Fx, 'src\System.pas', TT5.Src(['unit System;', 'interface', 'implementation', 'end.']));
    TT5.Put(Fx, 'src\uCsLog.pas', TT5.Src(['unit uCsLog;', 'interface', 'function CsPad(const S: string): string;', 'const',
      '  CsMax = 3;', 'implementation', 'function CsPad(const S: string): string;', 'begin', '  Result := S;', 'end;', 'end.']));
    var Chn: string:= Chain(LINKS);
    var Text: string:= TT5.Src(['unit uLongRcv;', 'interface', 'implementation', 'procedure P;', 'var S, T: string;', 'begin', '  T := S'])
      + Chn + '    .CsPad(''x'');'#10'  T := S'#10 + Chn.TrimRight([#10]) + '.'#10
      + TT5.Src(['    CsPad(''y'');', '  T := CsPad(''z'');', 'end;', 'procedure Q;', 'var A: array[0..CsMax] of Integer;', 'begin',
      'end;', 'procedure R;', 'var T: string;', 'begin', '  // Load the rows.', '  CsPad(''c'');',
      '  T := T; { don''t } // done.', '  CsPad(''d'');', 'end;', 'end.']);
    TT5.Put(Fx, 'src\uLongRcv.pas', Text);
    var Db: string:= Fx.P('lr.sqlite');
    TT5.Both(Fx, ['index', Src, '--db', Db]);
    var Rcv: string:= TT5.Both(Fx, ['sql', '--query', 'select count(*) n from refs r join files f on f.id=r.file_id where f.path like ''%uLongRcv.pas'' and r.name_text=''CsPad'' and r.kind=''call'' and length(coalesce(r.receiver_text,'''')) > 512', '--db', Db, '--json']);
    FRec.Add(IDS[0], TT5.Rx(Rcv, '\[\s*\[\s*2\s*\]\s*\]'), Rcv);
    var Out1: TArray<string>:= TT5.Grep(TT5.Both(Fx, ['lint', Src + '\uLongRcv.pas', '--db', Db, '--rule', RULE, '--quiet']), RULE);
    var Detail: string:= TT5.Bar(Out1);
    FRec.Add(IDS[1], Length(Hits(Out1, 'uLongRcv\.pas:20:')) = 0, Detail);
    FRec.Add(IDS[2], Length(Hits(Out1, 'uLongRcv\.pas:34:')) = 0, Detail);
    FRec.Add(IDS[3], Length(Hits(Out1, '''Replace''')) = 0, Detail);
    var Range: TArray<string>:= Hits(Out1, 'uLongRcv\.pas:38:17');
    FRec.Add(IDS[4], (Length(Range) = 1) and TT5.Rx(Range[0], '''CsMax'' is declared in unit uCsLog'), Detail);
    FRec.Add(IDS[5], Length(Hits(Out1, 'uLongRcv\.pas:45:3')) = 1, Detail);
    FRec.Add(IDS[6], Length(Hits(Out1, 'uLongRcv\.pas:47:3')) = 1, Detail);
    var Bare: TArray<string>:= Hits(Out1, 'uLongRcv\.pas:35:8');
    FRec.Add(IDS[7], (Length(Out1) = FOUR) and (Length(Bare) = 1) and TT5.Rx(Bare[0], '''CsPad'' is declared in unit uCsLog'), Detail);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnitMissingLongReceiverTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnitMissingLongReceiverTest.T1UnitMissingLongReceiverCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitMissingLongReceiverCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnitMissingLongReceiverTest);

end.