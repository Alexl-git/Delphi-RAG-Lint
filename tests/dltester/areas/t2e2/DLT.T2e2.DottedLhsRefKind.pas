unit DLT.T2e2.DottedLhsRefKind;

/// <summary>The base of a dotted assignment target (R.K := 1) is a READ, the member is a member-access with the base as receiver, no 'write' row is emitted, and the flow / dead-code rules stay quiet on those lines while four control findings still fire.</summary>
/// <remarks>Twin of run_dotted_lhs_ref_kind.ps1 (32 checks -> 32 test cases).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_dotted_lhs_ref_kind.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fDottedLhsRefKindTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner (32): index, the plain-assignment control, per dotted case base read / member-access with receiver / member mode / no write row, the nested leaf receiver, four lint controls, ten quiet lines.</summary>
    /// <param name="pId">Outcome id recorded by the fixture.</param>
    [TestCase('IndexExitsZero', 'IndexExitsZero')]
    [TestCase('ControlPlainBaseIsWrite', 'ControlPlainBaseIsWrite')]
    [TestCase('R_Base', 'R_Base')]
    [TestCase('R_Member', 'R_Member')]
    [TestCase('R_Mode', 'R_Mode')]
    [TestCase('R_NoWrite', 'R_NoWrite')]
    [TestCase('Obj_Base', 'Obj_Base')]
    [TestCase('Obj_Member', 'Obj_Member')]
    [TestCase('Obj_Mode', 'Obj_Mode')]
    [TestCase('Obj_NoWrite', 'Obj_NoWrite')]
    [TestCase('FSet_Base', 'FSet_Base')]
    [TestCase('FSet_Member', 'FSet_Member')]
    [TestCase('FSet_Mode', 'FSet_Mode')]
    [TestCase('FSet_NoWrite', 'FSet_NoWrite')]
    [TestCase('Inner_Base', 'Inner_Base')]
    [TestCase('Inner_Member', 'Inner_Member')]
    [TestCase('Inner_NoWrite', 'Inner_NoWrite')]
    [TestCase('NestedLeafReceiver', 'NestedLeafReceiver')]
    [TestCase('ControlUsedBeforeAssignment', 'ControlUsedBeforeAssignment')]
    [TestCase('ControlOverwriteBeforeRead', 'ControlOverwriteBeforeRead')]
    [TestCase('ControlUnusedLocal', 'ControlUnusedLocal')]
    [TestCase('ControlReferencedNeverSet', 'ControlReferencedNeverSet')]
    [TestCase('Quiet0', 'Quiet0')]
    [TestCase('Quiet1', 'Quiet1')]
    [TestCase('Quiet2', 'Quiet2')]
    [TestCase('Quiet3', 'Quiet3')]
    [TestCase('Quiet4', 'Quiet4')]
    [TestCase('Quiet5', 'Quiet5')]
    [TestCase('Quiet6', 'Quiet6')]
    [TestCase('Quiet7', 'Quiet7')]
    [TestCase('Quiet8', 'Quiet8')]
    [TestCase('Quiet9', 'Quiet9')]
    [Test] procedure DottedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  DLT.Engine,
  DLT.Json,
  DLT.WorkDir;

function LineOf(const pLines: TArray<string>; const pText: string): Integer;
begin
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pText then
      Exit(I + 1);
  Result:= -1;
end;

function FirstRef(const pDb: string; pLine: Integer): TDLSqlResult;
begin
  Result:= TT2e.Sql(pDb, 'select r.kind, r.name_text, coalesce(r.receiver_text,''<null>'') rcv, coalesce(ma.mode,''<none>'') mode ' +
    'from refs r left join member_accesses ma on ma.ref_id = r.id where r.start_line=' + IntToStr(pLine) +
    ' and r.kind <> ''write-through'' order by r.start_col');
end;

procedure RecCase(pO: TT2eOutcomes; const pDb: string; const pLines: TArray<string>; const pText, pBase, pMember, pMode, pPrefix: string);
begin
  var Q: TDLSqlResult:= FirstRef(pDb, LineOf(pLines, pText));
  pO.Rec(pPrefix + '_Base', (Q.RowCount >= 2) and (Q.Cell(0, 'kind') = 'read') and (Q.Cell(0, 'name_text') = pBase) and (Q.Cell(0, 'rcv') = '<null>'),
    pText + ': rows=' + IntToStr(Q.RowCount));
  var MemberRow: Integer:= -1;
  for var I: Integer:= 0 to Q.RowCount - 1 do
    if (Q.Cell(I, 'kind') = 'member-access') and (Q.Cell(I, 'name_text') = pMember) and (MemberRow < 0) then
      MemberRow:= I;
  pO.Rec(pPrefix + '_Member', (MemberRow >= 0) and (Q.Cell(MemberRow, 'rcv') = pBase), pText + ': member row=' + IntToStr(MemberRow));
  if pMode <> '' then
    pO.Rec(pPrefix + '_Mode', (MemberRow >= 0) and (Q.Cell(MemberRow, 'mode') = pMode), pText + ': mode of row ' + IntToStr(MemberRow));
  var Writes: Integer:= 0;
  for var I: Integer:= 0 to Q.RowCount - 1 do
    if Q.Cell(I, 'kind') = 'write' then
      Inc(Writes);
  pO.Rec(pPrefix + '_NoWrite', Writes = 0, pText + ': write rows=' + IntToStr(Writes));
end;
procedure TDLT2fDottedLhsRefKindTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dotlhs');
  var Pas: string:= TPath.Combine(FWork, 'uDotLhs.pas');
  TT2e.Put(Pas, '''
    unit uDotLhs;
    interface
    type
      TInner = record
        K: Integer;
      end;
      TRec = record
        K: Integer;
        Inner: TInner;
      end;
      TObj = class
      private
        FNever: Integer;
        FSet: TRec;
      public
        K: Integer;
        function GetNever: Integer;
        function GetSet: Integer;
      end;
    procedure UseR(const pR: TRec);
    procedure UseO(pO: TObj);
    procedure UseI(pI: Integer);
    procedure RecLocal;
    procedure ObjLocal;
    procedure NestedLocal;
    procedure Controls;
    implementation
    procedure UseR(const pR: TRec);
    begin
      UseI(pR.K);
    end;
    procedure UseO(pO: TObj);
    begin
      UseI(pO.K);
    end;
    procedure UseI(pI: Integer);
    begin
      if pI > 0 then Exit;
    end;
    function TObj.GetNever: Integer;
    begin
      Result := FNever;
    end;
    function TObj.GetSet: Integer;
    begin
      FSet.K := 1;
      Result := FSet.K;
    end;
    procedure RecLocal;
    var
      R: TRec;
    begin
      R.K := 1;
      UseR(R);
    end;
    procedure ObjLocal;
    var
      Obj: TObj;
    begin
      Obj := TObj.Create;
      Obj.K := 1;
      UseO(Obj);
    end;
    procedure NestedLocal;
    var
      R: TRec;
    begin
      R.Inner.K := 1;
      UseR(R);
    end;
    procedure Controls;
    var
      X, Y, Unused: Integer;
    begin
      UseI(Y);
      X := 1;
      X := 2;
      UseI(X);
    end;
    end.
    ''');
  var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
  var Db: string:= TPath.Combine(FWork, 'dotted.sqlite');
  var Ix: TDLRunResult:= TT2e.Eng(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  FO.Rec('IndexExitsZero', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
  var Q: TDLSqlResult:= FirstRef(Db, LineOf(Lines, 'Obj := TObj.Create;'));
  FO.Rec('ControlPlainBaseIsWrite', (Q.RowCount > 0) and (Q.Cell(0, 'kind') = 'write') and (Q.Cell(0, 'name_text') = 'Obj'), 'got ' + Q.Cell(0, 'kind') + '/' + Q.Cell(0, 'name_text'));
  RecCase(FO, Db, Lines, 'R.K := 1;', 'R', 'K', 'write', 'R');
  RecCase(FO, Db, Lines, 'Obj.K := 1;', 'Obj', 'K', 'write', 'Obj');
  RecCase(FO, Db, Lines, 'FSet.K := 1;', 'FSet', 'K', 'write', 'FSet');
  RecCase(FO, Db, Lines, 'R.Inner.K := 1;', 'R', 'Inner', '', 'Inner');
  Q:= FirstRef(Db, LineOf(Lines, 'R.Inner.K := 1;'));
  var Leaf: string:= '<none>';
  for var I: Integer:= Q.RowCount - 1 downto 0 do
    if (Q.Cell(I, 'kind') = 'member-access') and (Q.Cell(I, 'name_text') = 'K') then
      Leaf:= Q.Cell(I, 'rcv');
  FO.Rec('NestedLeafReceiver', Leaf = 'R.Inner', 'leaf receiver=' + Leaf);
  var F: TDLFindings:= TDLJson.Findings(TT2e.Eng(['lint', Pas, '--db', Db, '--json', '--enable',
    'used-before-assignment,overwrite-before-read,referenced-never-set,unused-local']).StdOut);
  FO.Rec('ControlUsedBeforeAssignment', F.Has('used-before-assignment', LineOf(Lines, 'UseI(Y);')), F.Summary);
  FO.Rec('ControlOverwriteBeforeRead', F.Has('overwrite-before-read', LineOf(Lines, 'X := 1;')), F.Summary);
  FO.Rec('ControlUnusedLocal', F.Has('unused-local', LineOf(Lines, 'X, Y, Unused: Integer;')), F.Summary);
  FO.Rec('ControlReferencedNeverSet', F.Has('referenced-never-set', LineOf(Lines, 'FNever: Integer;')), F.Summary);
  var Quiet: TArray<string>:= ['R.K := 1;', 'UseR(R);', 'Obj := TObj.Create;', 'Obj.K := 1;', 'UseO(Obj);', 'R.Inner.K := 1;', 'FSet.K := 1;', 'FSet: TRec;', 'R: TRec;', 'Obj: TObj;'];
  for var N: Integer:= 0 to High(Quiet) do
  begin
    var Bad: string:= '';
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Trim = Quiet[N] then
        for var Rule: string in ['used-before-assignment', 'overwrite-before-read', 'referenced-never-set', 'unused-local'] do
          if F.Has(Rule, I + 1) then
            Bad:= Bad + Rule + '@' + IntToStr(I + 1) + ' ';
    FO.Rec('Quiet' + IntToStr(N), Bad = '', 'no flow/dead-code finding on ' + Quiet[N] + ': ' + Bad);
  end;end;

procedure TDLT2fDottedLhsRefKindTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fDottedLhsRefKindTest.DottedCheck(const pId: string);
begin
  FO.Expect(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fDottedLhsRefKindTest);

end.
