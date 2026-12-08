unit DLT.T4cs5.RenameLocalScope;

/// <summary>Twin of run_rename_local_scope.ps1 (E-RENAME-LOCAL-REFUSED, E-SYNCFWD-HEADERS, E-BUILDLOCAL-BYTES, wave 146): a symbol declared inside a routine is proved inside that routine in every form of the verb (l cases: --kind symbol plan, --qname dry run and apply, --kind param give the same 4 edits; positive controls l4 / l8 / l9 still refuse), a parameter rename covers declaration, implementation header and body (l5-l7), `--kind param` syncs the ONE header the routine implements and not a sibling overload or another class (s cases), and on a non-ASCII line the edits carry CHARACTER columns in a UTF-8-with-BOM and an ANSI file (b cases, plan and apply).</summary>
/// <remarks>36 runner checks -> 36 tests, 1:1. Spawned engine; UNGATED switch set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_local_scope.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameLocalScopeTest = class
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
    procedure T1LocalScopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T4cs5.Common;  // dl:ok uses-global-census@34d1 -- REVIEWED 2026-12-07 LINT168: the twin names only the s5_ungated const of the shared Common unit by design: Common is the one fixture-constants unit of the area and the twins must stay independent of its other helpers

const
  UNITS_B: array[0..1] of string = ('LsE8.pas', 'LsEA.pas');

function IdB(const pUnit, pTag: string): string;
begin
  Result:= pTag + ' ' + pUnit + ' ';
end;

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= ['l1 --kind symbol: 4 edits, 0 undecided',
    'l2 --qname --dry-run: exit 0, 4 edits', 'l2 --qname --dry-run: no refusal notes',
    'l3 --kind param: 4 edits, 0 undecided', 'l3b --qname applies, exit 0', 'l3b the routine renamed',
    'l3b the other unit untouched', 'l3b TA.Capt''s own R untouched',
    'l4 the routine already uses the new name: [capture-local]', 'l4 apply refuses, exit 2, bytes same',
    'l8 an include inside the routine: [no-ref-occurrence]', 'l9 a unit-level symbol still answers for the other unit: [bare-unbound]',
    'l5 the implementation header is an edit', 'l5 declaration + header + 2 body sites, 0 undecided', 'l6 TB.Go''s header is not an edit',
    'l7 a field of the class named the new name, unused in the routine: 0 undecided',
    's1 the method''s own declaration is an edit', 's1 own header and body are edits', 's1 the sibling overload is not touched',
    's1 another class''s method is not touched', 's2 a free routine: its own forward header, not the overload''s',
    's3 a default value only in the declaration still matches', 's4 an implementation header with no list still finds the declaration',
    's5 grouped and ungrouped lists match'];
  for var U: string in UNITS_B do
    Result:= Result + [IdB(U, 'b1') + 'plan by character column: 4 edits, 0 undecided', IdB(U, 'b1') + 'the column is the character''s',
      IdB(U, 'b2') + 'the byte column finds it too (a lint finding''s)', IdB(U, 'b3') + 'applies, exit 0',
      IdB(U, 'b3') + 'every site rewritten', IdB(U, 'b3') + 'encoding kept'];
end;

const
  LSA = '''
    unit LsA;

    interface

    type
      TA = class
      public
        Caption: Integer;
        Used: Integer;
        procedure Go(pX: Integer);
        procedure Capt;
        procedure WithInc;
      end;
      TB = class
      public
        procedure Go(pX: Integer);
      end;

    var
      GlobalR: Integer;

    implementation

    procedure TA.Go(pX: Integer);
    var
      R: Integer;
    begin
      R:= pX;
      Inc(R);
      pX:= R;
    end;

    procedure TA.Capt;
    var
      R: Integer;
    begin
      R:= 1;
      Used:= R;
    end;

    procedure TA.WithInc;
    var
      Q: Integer;
    begin
      Q:= 1;
      {$I LsInc.inc}
    end;

    procedure TB.Go(pX: Integer);
    begin
      pX:= 2;
    end;

    end.
    ''';

  LSB = '''
    unit LsB;

    interface

    implementation

    procedure Other;
    begin
      R:= 1;
      pX:= 1;
      GlobalR:= 1;
      with Foo do
        ARect:= 2;
    end;

    end.
    ''';

  LSC = '''
    unit LsC;

    interface

    type
      TA = class
      public
        procedure Ov(pX: Integer); overload;
        procedure Ov(pX: string); overload;
        procedure Bare(pZ: Integer);
        procedure Def(pD: Integer = 0);
        procedure Grp(pG, pH: Integer);
      end;
      TB = class
      public
        procedure Ov(pX: Integer);
      end;

    procedure Free1(pX: Integer); overload;
    procedure Free1(pX: string); overload;

    implementation

    procedure TA.Ov(pX: Integer);
    begin
      pX:= 1;
    end;

    procedure TA.Ov(pX: string);
    begin
      pX:= '';
    end;

    procedure TA.Bare;
    begin
      pZ:= 1;
    end;

    procedure TA.Def(pD: Integer);
    begin
      pD:= 1;
    end;

    procedure TA.Grp(pG: Integer; pH: Integer);
    begin
      pG:= pH;
    end;

    procedure TB.Ov(pX: Integer);
    begin
      pX:= 2;
    end;

    procedure Free1(pX: Integer);
    begin
      pX:= 3;
    end;

    procedure Free1(pX: string);
    begin
      pX:= '';
    end;

    end.
    ''';

  /// <summary>The runner's $Bytes template: ~ is one non-ASCII character (a byte column and a character column differ after it).</summary>
  BYTES_TEMPLATE = '''
    unit NAME;

    interface

    implementation

    type
      TP = record
        Z: Integer;
      end;

    procedure Go;
    var
      N: TP;
      {~} R: Integer;
    begin
      {~} R:= 1; Inc(R);
      {~} with N do R:= 2;
    end;

    end.
    ''';

function Crlf(const pText: string): string;
begin
  Result:= pText.Replace(#13#10, #10).Replace(#10, #13#10);
end;

function InList(const pList: TArray<Integer>; pV: Integer): Boolean;
begin
  Result:= False;
  for var X: Integer in pList do
    if X = pV then
      Exit(True);
end;

procedure TDLT4cs5RenameLocalScopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5localscope');
  try
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('fx.sqlite');
    var Umlaut: string:= string(Char($FC));  // dl:ok magic-literal@eda3 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Ansi: TEncoding:= TEncoding.GetEncoding(1252);  // dl:ok large-magic-number@73df, magic-literal@73df -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins; REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Utf8Bom: TEncoding:= TUTF8Encoding.Create(True);
    try
      var ResetFx: TProc:= procedure
        begin
          Fx.Put('src\LsA.pas', LSA);
          Fx.Put('src\LsB.pas', LSB);
          Fx.Put('src\LsInc.inc', '  Q:= 2;'#13#10);
          Fx.Put('src\LsC.pas', LSC);
          S5PutBytes(TPath.Combine(Src, 'LsE8.pas'), Utf8Bom.GetPreamble + Utf8Bom.GetBytes(Crlf(BYTES_TEMPLATE.Replace('NAME', 'LsE8').Replace('~', Umlaut))));
          S5PutBytes(TPath.Combine(Src, 'LsEA.pas'), Ansi.GetBytes(Crlf(BYTES_TEMPLATE.Replace('NAME', 'LsEA').Replace('~', Umlaut))));
        end;
      var TextOf: TFunc<string, string>:= function(pName: string): string
        begin
          Result:= TFile.ReadAllText(TPath.Combine(Src, pName), TEncoding.ASCII);
        end;
      var LineOf: TFunc<string, string, Integer>:= function(pUnit: string; pExact: string): Integer
        begin
          Result:= 0;
          var Ls: TArray<string>:= TextOf(pUnit).Split([#13#10]);
          for var I: Integer:= 0 to High(Ls) do
            if CompareStr(Ls[I], pExact) = 0 then
              Exit(I + 1);
        end;
      var Eng: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
        begin
          Result:= S5Go(Fx, Fx.Work, pArgs);
        end;
      // the runner's Param-Plan / Plan-Symbol: stdout only (2>$null), parsed JSON, edit lines / refusal kinds
      var Plan: TFunc<TArray<string>, TJSONValue>:= function(pArgs: TArray<string>): TJSONValue
        begin
          Result:= TJSONObject.ParseJSONValue(Eng(pArgs).StdOut);
        end;
      var ParamPlan: TFunc<string, Integer, Integer, string, TJSONValue>:= function(pUnit: string; pLine: Integer; pCol: Integer; pTo: string): TJSONValue
        begin
          Result:= Plan(['rename', '--kind', 'param', '--in', TPath.Combine(Src, pUnit), '--line', IntToStr(pLine), '--col', IntToStr(pCol), '--to', pTo, '--db', Db, '--plan', '--json']);
        end;
      var SymPlan: TFunc<string, string, TJSONValue>:= function(pQ: string; pTo: string): TJSONValue
        begin
          Result:= Plan(['rename', '--kind', 'symbol', '--name', pQ, '--to', pTo, '--db', Db, '--library-db', 'none', '--plan', '--json']);
        end;
      var Lines: TFunc<TJSONValue, TArray<Integer>>:= function(pJ: TJSONValue): TArray<Integer>
        begin
          Result:= nil;
          for var E: TJSONObject in C4Objs(pJ, 'edits') do
            Result:= Result + [C4Int(E, 'line')];
        end;
      var Kinds: TFunc<TJSONValue, string>:= function(pJ: TJSONValue): string
        begin
          Result:= '';
          for var E: TJSONObject in C4Objs(pJ, 'refusals') do
            Result:= Result + '|' + C4Str(E, 'kind');
        end;
      var FourClean: TFunc<TJSONValue, Boolean>:= function(pJ: TJSONValue): Boolean
        begin
          Result:= (pJ <> nil) and (C4Len(pJ, 'edits') = 4) and (C4Len(pJ, 'refusals') = 0);  // dl:ok magic-literal@c85f -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        end;
      ResetFx();
      S5Go(Fx, Fx.Work, ['index', Src, '--db', Db, '--library-db', 'none']);
      var A: string:= TPath.Combine(Src, 'LsA.pas');
      var LineR: Integer:= 0;
      var Ls: TArray<string>:= TextOf('LsA.pas').Split([#13#10]);
      for var I: Integer:= 0 to High(Ls) do
        if (LineR = 0) and Ls[I].StartsWith('  R: Integer;') then
          LineR:= I + 1;
      // A local: the same answer in all three forms
      var J: TJSONValue:= SymPlan('LsA.TA.Go.R', 'ARect');
      try
        FRec.Add('l1 --kind symbol: 4 edits, 0 undecided', FourClean(J), '');
      finally
        J.Free;
      end;
      var R: TDLProcResult:= Eng(['rename', '--qname', 'LsA.TA.Go.R', '--to', 'ARect', '--db', Db, '--library-db', 'none', '--dry-run']);
      FRec.Add('l2 --qname --dry-run: exit 0, 4 edits', (R.ExitCode = 0) and C4Rx(R.Both, 'Dry run: 4 edit'), R.Both);
      FRec.Add('l2 --qname --dry-run: no refusal notes', not C4Rx(R.Both, 'note:'), R.Both);
      R:= Eng(['rename', '--kind', 'param', '--in', A, '--line', IntToStr(LineR), '--col', '3', '--to', 'ARect', '--db', Db, '--plan', '--json']);
      J:= TJSONObject.ParseJSONValue(R.StdOut);
      try
        FRec.Add('l3 --kind param: 4 edits, 0 undecided', FourClean(J), R.StdOut);
      finally
        J.Free;
      end;
      R:= Eng(['rename', '--qname', 'LsA.TA.Go.R', '--to', 'ARect', '--db', Db, '--library-db', 'none']);
      FRec.Add('l3b --qname applies, exit 0', R.ExitCode = 0, R.Both);
      FRec.Add('l3b the routine renamed', C4Rx(TextOf('LsA.pas'), 'ARect:= pX;\s+Inc\(ARect\);\s+pX:= ARect;'), TextOf('LsA.pas'));
      FRec.Add('l3b the other unit untouched', TextOf('LsB.pas') = Crlf(LSB), '');
      FRec.Add('l3b TA.Capt''s own R untouched', C4Rx(TextOf('LsA.pas'), 'R:= 1;\s+Used:= R;'), TextOf('LsA.pas'));
      ResetFx();
      // Positive controls: the scope does not blind the proof
      J:= SymPlan('LsA.TA.Capt.R', 'Used');
      try
        FRec.Add('l4 the routine already uses the new name: [capture-local]', Kinds(J).Contains('|capture-local'), Kinds(J));
      finally
        J.Free;
      end;
      R:= Eng(['rename', '--qname', 'LsA.TA.Capt.R', '--to', 'Used', '--db', Db, '--library-db', 'none']);
      FRec.Add('l4 apply refuses, exit 2, bytes same', (R.ExitCode = 2) and C4Rx(R.Both, 'refused \[capture-local\]') and C4Rx(TextOf('LsA.pas'), 'R:= 1;\s+Used:= R;'), R.Both);
      J:= SymPlan('LsA.TA.WithInc.Q', 'Qq');
      try
        FRec.Add('l8 an include inside the routine: [no-ref-occurrence]', Kinds(J).Contains('|no-ref-occurrence'), Kinds(J));
      finally
        J.Free;
      end;
      J:= SymPlan('LsA.GlobalR', 'GlobalS');
      try
        FRec.Add('l9 a unit-level symbol still answers for the other unit: [bare-unbound]', Kinds(J).Contains('|bare-unbound'), Kinds(J));
      finally
        J.Free;
      end;
      // A parameter: declaration, implementation header and body
      J:= SymPlan('LsA.TA.Go.pX', 'ARect');
      try
        var PL: TArray<Integer>:= Lines(J);
        var Hdr: Integer:= LineOf('LsA.pas', 'procedure TA.Go(pX: Integer);');
        FRec.Add('l5 the implementation header is an edit', InList(PL, Hdr), 'hdr=' + IntToStr(Hdr));
        FRec.Add('l5 declaration + header + 2 body sites, 0 undecided', (Length(PL) = 4) and (C4Len(J, 'refusals') = 0), '');  // dl:ok magic-literal@8fb4 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        FRec.Add('l6 TB.Go''s header is not an edit', not InList(PL, LineOf('LsA.pas', 'procedure TB.Go(pX: Integer);')), '');
      finally
        J.Free;
      end;
      J:= SymPlan('LsA.TA.Go.R', 'Caption');
      try
        FRec.Add('l7 a field of the class named the new name, unused in the routine: 0 undecided', FourClean(J), '');
      finally
        J.Free;
      end;
      // --kind param: the one header the routine implements
      var DeclInt: Integer:= LineOf('LsC.pas', '    procedure Ov(pX: Integer); overload;');
      var DeclStr: Integer:= LineOf('LsC.pas', '    procedure Ov(pX: string); overload;');
      var HdrInt: Integer:= LineOf('LsC.pas', 'procedure TA.Ov(pX: Integer);');
      var HdrStr: Integer:= LineOf('LsC.pas', 'procedure TA.Ov(pX: string);');
      var DeclTB: Integer:= LineOf('LsC.pas', '    procedure Ov(pX: Integer);');
      var HdrTB: Integer:= LineOf('LsC.pas', 'procedure TB.Ov(pX: Integer);');
      J:= ParamPlan('LsC.pas', HdrInt, 17, 'pQ');  // dl:ok large-magic-number@ff44 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
      try
        var QL: TArray<Integer>:= Lines(J);
        FRec.Add('s1 the method''s own declaration is an edit', InList(QL, DeclInt), '');
        FRec.Add('s1 own header and body are edits', InList(QL, HdrInt) and InList(QL, HdrInt + 2), '');
        FRec.Add('s1 the sibling overload is not touched', not InList(QL, DeclStr) and not InList(QL, HdrStr), '');
        FRec.Add('s1 another class''s method is not touched', not InList(QL, DeclTB) and not InList(QL, HdrTB), '');
      finally
        J.Free;
      end;
      J:= ParamPlan('LsC.pas', LineOf('LsC.pas', 'procedure Free1(pX: Integer);'), 17, 'pQ');  // dl:ok large-magic-number@d069 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
      try
        var QL: TArray<Integer>:= Lines(J);
        FRec.Add('s2 a free routine: its own forward header, not the overload''s',
          InList(QL, LineOf('LsC.pas', 'procedure Free1(pX: Integer); overload;')) and not InList(QL, LineOf('LsC.pas', 'procedure Free1(pX: string); overload;')), '');
      finally
        J.Free;
      end;
      J:= ParamPlan('LsC.pas', LineOf('LsC.pas', 'procedure TA.Def(pD: Integer);'), 18, 'pQ');  // dl:ok large-magic-number@ce87 -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
      try
        FRec.Add('s3 a default value only in the declaration still matches', InList(Lines(J), LineOf('LsC.pas', '    procedure Def(pD: Integer = 0);')), '');
      finally
        J.Free;
      end;
      J:= ParamPlan('LsC.pas', LineOf('LsC.pas', 'procedure TA.Bare;') + 2, 3, 'pQ');
      try
        FRec.Add('s4 an implementation header with no list still finds the declaration', InList(Lines(J), LineOf('LsC.pas', '    procedure Bare(pZ: Integer);')), '');
      finally
        J.Free;
      end;
      J:= ParamPlan('LsC.pas', LineOf('LsC.pas', 'procedure TA.Grp(pG: Integer; pH: Integer);'), 18, 'pQ');  // dl:ok large-magic-number@3cea -- REVIEWED 2026-12-06 DTEST4C: expected fixture line number or literal copied from the runner check this test twins
      try
        FRec.Add('s5 grouped and ungrouped lists match', InList(Lines(J), LineOf('LsC.pas', '    procedure Grp(pG, pH: Integer);')), '');
      finally
        J.Free;
      end;
      // --kind param on a non-ASCII line: character columns
      for var UName: string in UNITS_B do
      begin
        var F: string:= TPath.Combine(Src, UName);
        var Enc: TEncoding:= (if UName = 'LsE8.pas' then TEncoding.UTF8 else Ansi);
        var Decl: Integer:= 0;
        var DLs: TArray<string>:= Enc.GetString(TFile.ReadAllBytes(F)).Split([#13#10]);
        for var I: Integer:= 0 to High(DLs) do
          if DLs[I].Contains('R: Integer;') then
            Decl:= I + 1;
        J:= ParamPlan(UName, Decl, 7, 'ARect');
        try
          FRec.Add(IdB(UName, 'b1') + 'plan by character column: 4 edits, 0 undecided', FourClean(J), '');
          var Cols: TArray<Integer>:= nil;
          for var E: TJSONObject in C4Objs(J, 'edits') do
            if C4Int(E, 'line') = Decl then
              Cols:= Cols + [C4Int(E, 'col')];
          FRec.Add(IdB(UName, 'b1') + 'the column is the character''s', (Length(Cols) = 1) and (Cols[0] = 7), '');  // dl:ok magic-literal@6dd8 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        finally
          J.Free;
        end;
        J:= ParamPlan(UName, Decl, 8, 'ARect');
        try
          FRec.Add(IdB(UName, 'b2') + 'the byte column finds it too (a lint finding''s)', (J <> nil) and (C4Len(J, 'edits') = 4), '');  // dl:ok magic-literal@c8d9 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        finally
          J.Free;
        end;
        var Before: TBytes:= Copy(TFile.ReadAllBytes(F), 0, 3);  // dl:ok magic-literal@4a81 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        R:= Eng(['rename', '--kind', 'param', '--in', F, '--line', IntToStr(Decl), '--col', '7', '--to', 'ARect', '--db', Db, '--apply']);
        var After: string:= Enc.GetString(TFile.ReadAllBytes(F));
        var Mark: string:= '{' + Umlaut + '}';
        FRec.Add(IdB(UName, 'b3') + 'applies, exit 0', R.ExitCode = 0, R.Both);
        FRec.Add(IdB(UName, 'b3') + 'every site rewritten',
          After.Contains(Mark + ' ARect: Integer;') and After.Contains(Mark + ' ARect:= 1; Inc(ARect);') and After.Contains(Mark + ' with N do ARect:= 2;'), After);
        FRec.Add(IdB(UName, 'b3') + 'encoding kept', C4SameBytes(Copy(TFile.ReadAllBytes(F), 0, 3), Before), '');  // dl:ok magic-literal@d6f7 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
      end;
    finally
      Utf8Bom.Free;
      Ansi.Free;
    end;
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameLocalScopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameLocalScopeTest.T1LocalScopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1LocalScopeCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameLocalScopeTest);

end.
