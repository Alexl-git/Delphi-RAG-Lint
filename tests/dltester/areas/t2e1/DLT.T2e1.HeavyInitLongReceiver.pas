unit DLT.T2e1.HeavyInitLongReceiver;

/// <summary>heavy-initialization on a call after a >512-char receiver the index does not keep as a member: `.Reset` after a lost receiver stays quiet, `.ExecSQL` after one fires a database finding, a bare Reset(F) fires a file-system finding.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (5 Checks -> 5 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_heavy_init_long_receiver.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eHeavyInitLongReceiverTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Precondition: the chained Reset carries its >512-char receiver text.</summary>
    [Test] procedure PreconditionLongReceiverRecorded;
    /// <summary>NEG: .Reset after a receiver the index lost -> nothing.</summary>
    [Test] procedure NegResetAfterLostReceiver;
    /// <summary>NEG: .Reset after a short receiver -> nothing.</summary>
    [Test] procedure NegResetAfterShortReceiver;
    /// <summary>POS: .ExecSQL after a receiver the index lost -> one database finding.</summary>
    [Test] procedure PosExecSqlAfterLostReceiver;
    /// <summary>Bare Reset(F) -> one file-system finding (2 findings in all).</summary>
    [Test] procedure BareResetFileSystemFinding;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

const
  CHAIN_LINKS = 12;

procedure TDLT2eHeavyInitLongReceiverTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('heavyrcv');
  var Link: string:= '    .Replace(''@@ABCDEFGHIJKLMNOPQRSTUVWXYZ@@'', ''abcdefghijkl'')' + sLineBreak;
  var Chain: string:= '';
  for var I: Integer:= 1 to CHAIN_LINKS do
    Chain:= Chain + Link;
  var Pre: string:= 'unit %s;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'var S: string;' + sLineBreak + 'initialization' + sLineBreak + '  S' + sLineBreak;
  TT2e.Put(TPath.Combine(FWork, 'System.pas'), 'unit System;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'end.' + sLineBreak);
  TT2e.Put(TPath.Combine(FWork, 'uLong.pas'), Format(Pre, ['uLong']) + Chain + '    .Reset;' + sLineBreak + 'end.' + sLineBreak);
  TT2e.Put(TPath.Combine(FWork, 'uLongDb.pas'), Format(Pre, ['uLongDb']) + Chain + '    .ExecSQL;' + sLineBreak + 'end.' + sLineBreak);
  TT2e.Put(TPath.Combine(FWork, 'uShort.pas'), Format(Pre, ['uShort']).Replace('  S' + sLineBreak, '') + '  S.Replace(''a'',''b'').Reset;' + sLineBreak + 'end.' + sLineBreak);
  TT2e.Put(TPath.Combine(FWork, 'uBare.pas'), 'unit uBare;' + sLineBreak + 'interface' + sLineBreak + 'implementation' + sLineBreak + 'var F: Text;' + sLineBreak + 'initialization' + sLineBreak + '  Reset(F);' + sLineBreak + 'end.' + sLineBreak);
  var Db: string:= TPath.Combine(FWork, 'heavy.sqlite');
  TT2e.Idx(FWork, Db);
  var P: TDLSqlResult:= TT2e.Sql(Db, 'select count(*) n from refs r join files f on f.id=r.file_id where f.path like ''%uLong.pas'' and r.name_text=''Reset'' and length(coalesce(r.receiver_text,'''')) > 512');
  FO.Rec('PreconditionLongReceiverRecorded', P.Parsed and (P.RowCount = 1) and (P.Rows[0][0] <> '0'), 'rows=' + IntToStr(P.RowCount));
  var Out: TList<string>:= TList<string>.Create;
  try
    for var L: string in TT2e.Eng(['lint-all', '--db', Db, '--rule', 'heavy-initialization'], FWork).Both.Split([#10]) do
      if L.Contains('heavy-initialization:') then
        Out.Add(L.Trim);
    var All: string:= string.Join(' | ', Out.ToArray);
    var NLong: Integer:= 0;
    var NShort: Integer:= 0;
    var Db1: string:= '';
    var Bare: string:= '';
    var NBare: Integer:= 0;
    for var L: string in Out do
    begin
      if L.Contains('\uLong.pas') then Inc(NLong);
      if L.Contains('\uShort.pas') then Inc(NShort);
      if L.Contains('\uLongDb.pas') then Db1:= L;
      if L.Contains('\uBare.pas:6:3') then
      begin
        Inc(NBare);
        Bare:= L;
      end;
    end;
    FO.Rec('NegResetAfterLostReceiver', NLong = 0, All);
    FO.Rec('NegResetAfterShortReceiver', NShort = 0, All);
    FO.Rec('PosExecSqlAfterLostReceiver', Db1.Contains('database'), All);
    FO.Rec('BareResetFileSystemFinding', (Out.Count = 2) and (NBare = 1) and Bare.Contains('file system'), All);
  finally
    Out.Free;
  end;
end;

procedure TDLT2eHeavyInitLongReceiverTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eHeavyInitLongReceiverTest.PreconditionLongReceiverRecorded;
begin
  FO.Expect('PreconditionLongReceiverRecorded');
end;

procedure TDLT2eHeavyInitLongReceiverTest.NegResetAfterLostReceiver;
begin
  FO.Expect('NegResetAfterLostReceiver');
end;

procedure TDLT2eHeavyInitLongReceiverTest.NegResetAfterShortReceiver;
begin
  FO.Expect('NegResetAfterShortReceiver');
end;

procedure TDLT2eHeavyInitLongReceiverTest.PosExecSqlAfterLostReceiver;
begin
  FO.Expect('PosExecSqlAfterLostReceiver');
end;

procedure TDLT2eHeavyInitLongReceiverTest.BareResetFileSystemFinding;
begin
  FO.Expect('BareResetFileSystemFinding');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eHeavyInitLongReceiverTest);

end.
