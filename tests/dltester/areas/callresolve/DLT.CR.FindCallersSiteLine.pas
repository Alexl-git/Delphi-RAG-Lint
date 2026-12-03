unit DLT.CR.FindCallersSiteLine;

/// <summary>`query find-callers --resolved` reports, per arm (call, property read, enum read,
/// parenless call, callback), the SITE line as `line` and the caller's declaration line as
/// `caller_line`, and the text form prints the same site line.</summary>
/// <remarks>Twin of tests\callresolve\run_find_callers_site_line.ps1 (5 arms x 5 Check lines =
/// 25 checks -> 25 tests: each Check line is one method run as 5 [TestCase]s, one per arm; same
/// expectations and fixture). Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_find_callers_site_line.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrFindCallersSiteLineTest = class
  strict private
    FWork: string;
    FDb: string;
    FUnit: string;
    procedure Pick(const pName, pCaller, pConf, pMode: string; out pLine, pCallerLine, pCount: Integer);
  public
    /// <summary>Indexes the inline uSiteLine fixture once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Fixture control: the declaration line is not the site line.</summary>
    /// <param name="pArm">Arm name (message only).</param>
    /// <param name="pName">Target name asked for.</param>
    /// <param name="pCaller">Calling routine.</param>
    /// <param name="pTag">Marker suffix.</param>
    /// <param name="pConf">Expected confidence or '-'.</param>
    /// <param name="pMode">Expected mode or '-'.</param>
    [Test]
    [TestCase('call', 'call,Target,CallIt,CALL,certain,-')]
    [TestCase('property', 'property,Count,ReadProp,PROP,-,read')]
    [TestCase('enum', 'enum,clGreenX,UseEnum,ENUM,-,read')]
    [TestCase('parenless', 'parenless,NextId,UseParenless,PARENLESS,certain,-')]
    [TestCase('callback', 'callback,Pred,PassCb,CB,callback,-')]
    procedure FixtureControl(const pArm, pName, pCaller, pTag, pConf, pMode: string);
    /// <summary>JSON: exactly one row for the caller (arm-specific confidence / mode).</summary>
    /// <param name="pArm">Arm name (message only).</param>
    /// <param name="pName">Target name asked for.</param>
    /// <param name="pCaller">Calling routine.</param>
    /// <param name="pTag">Marker suffix.</param>
    /// <param name="pConf">Expected confidence or '-'.</param>
    /// <param name="pMode">Expected mode or '-'.</param>
    [Test]
    [TestCase('call', 'call,Target,CallIt,CALL,certain,-')]
    [TestCase('property', 'property,Count,ReadProp,PROP,-,read')]
    [TestCase('enum', 'enum,clGreenX,UseEnum,ENUM,-,read')]
    [TestCase('parenless', 'parenless,NextId,UseParenless,PARENLESS,certain,-')]
    [TestCase('callback', 'callback,Pred,PassCb,CB,callback,-')]
    procedure JsonOneRow(const pArm, pName, pCaller, pTag, pConf, pMode: string);
    /// <summary>JSON: `line` is the SITE line.</summary>
    /// <param name="pArm">Arm name (message only).</param>
    /// <param name="pName">Target name asked for.</param>
    /// <param name="pCaller">Calling routine.</param>
    /// <param name="pTag">Marker suffix.</param>
    /// <param name="pConf">Expected confidence or '-'.</param>
    /// <param name="pMode">Expected mode or '-'.</param>
    [Test]
    [TestCase('call', 'call,Target,CallIt,CALL,certain,-')]
    [TestCase('property', 'property,Count,ReadProp,PROP,-,read')]
    [TestCase('enum', 'enum,clGreenX,UseEnum,ENUM,-,read')]
    [TestCase('parenless', 'parenless,NextId,UseParenless,PARENLESS,certain,-')]
    [TestCase('callback', 'callback,Pred,PassCb,CB,callback,-')]
    procedure JsonLineIsSite(const pArm, pName, pCaller, pTag, pConf, pMode: string);
    /// <summary>JSON: `caller_line` is the caller's declaration line.</summary>
    /// <param name="pArm">Arm name (message only).</param>
    /// <param name="pName">Target name asked for.</param>
    /// <param name="pCaller">Calling routine.</param>
    /// <param name="pTag">Marker suffix.</param>
    /// <param name="pConf">Expected confidence or '-'.</param>
    /// <param name="pMode">Expected mode or '-'.</param>
    [Test]
    [TestCase('call', 'call,Target,CallIt,CALL,certain,-')]
    [TestCase('property', 'property,Count,ReadProp,PROP,-,read')]
    [TestCase('enum', 'enum,clGreenX,UseEnum,ENUM,-,read')]
    [TestCase('parenless', 'parenless,NextId,UseParenless,PARENLESS,certain,-')]
    [TestCase('callback', 'callback,Pred,PassCb,CB,callback,-')]
    procedure JsonCallerLineIsDecl(const pArm, pName, pCaller, pTag, pConf, pMode: string);
    /// <summary>Text form: the row prints the SITE line, agreeing with JSON.</summary>
    /// <param name="pArm">Arm name (message only).</param>
    /// <param name="pName">Target name asked for.</param>
    /// <param name="pCaller">Calling routine.</param>
    /// <param name="pTag">Marker suffix.</param>
    /// <param name="pConf">Expected confidence or '-'.</param>
    /// <param name="pMode">Expected mode or '-'.</param>
    [Test]
    [TestCase('call', 'call,Target,CallIt,CALL,certain,-')]
    [TestCase('property', 'property,Count,ReadProp,PROP,-,read')]
    [TestCase('enum', 'enum,clGreenX,UseEnum,ENUM,-,read')]
    [TestCase('parenless', 'parenless,NextId,UseParenless,PARENLESS,certain,-')]
    [TestCase('callback', 'callback,Pred,PassCb,CB,callback,-')]
    procedure TextPrintsSiteLine(const pArm, pName, pCaller, pTag, pConf, pMode: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR.G3Util,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLCrFindCallersSiteLineTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('fcsiteline');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  FUnit:= TPath.Combine(Src, 'uSiteLine.pas');
  TDLWorkDir.WriteAsciiCrlf(FUnit, '''
      unit uSiteLine;

      interface

      type
        TColourX = (clRedX, clGreenX);
        TPickPred = function(const AItem: string): Boolean;

        TBox = class
        private
          FCount: Integer;
        public
          property Count: Integer read FCount write FCount;
        end;

      implementation

      procedure Target(A: Integer);
      begin
        Writeln(A);
      end;

      function NextId: Integer;
      begin
        Result := 1;
      end;

      function Pred(const AItem: string): Boolean;
      begin
        Result := AItem <> '';
      end;

      procedure Choose(P: TPickPred);
      begin
        if Assigned(P) then Writeln('chosen');
      end;

      procedure CallIt; // DECL-CALL
      var
        I: Integer;
      begin
        I := 2;
        Writeln(I);
        Target(I); // SITE-CALL
      end;

      procedure ReadProp(B: TBox); // DECL-PROP
      var
        N: Integer;
      begin
        N := 0;
        N := B.Count; // SITE-PROP
        Writeln(N);
      end;

      procedure UseEnum; // DECL-ENUM
      var
        C: TColourX;
      begin
        Writeln('x');
        C := clGreenX; // SITE-ENUM
        Writeln(Ord(C));
      end;

      procedure UseParenless; // DECL-PARENLESS
      var
        N: Integer;
      begin
        Writeln('x');
        N := NextId; // SITE-PARENLESS
        Writeln(N);
      end;

      procedure PassCb; // DECL-CB
      begin
        Writeln('x');
        Choose(Pred); // SITE-CB
      end;

      end.
      ''');
  FDb:= TPath.Combine(FWork, 'siteline.sqlite');
  TDLEngine.Run(['index', Src, '--db', FDb], FWork);
end;

procedure TDLCrFindCallersSiteLineTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrFindCallersSiteLineTest.Pick(const pName, pCaller, pConf, pMode: string; out pLine, pCallerLine, pCount: Integer);
begin
  pLine:= 0;
  pCallerLine:= 0;
  pCount:= 0;
  for var R: TG3Caller in TG3.FindCallers(FDb, FWork, pName) do
    if R.CallerQName.EndsWith(pCaller) and ((pConf = '-') or (R.Confidence = pConf)) and ((pMode = '-') or (R.Mode = pMode)) then
    begin
      Inc(pCount);
      pLine:= R.Line;
      pCallerLine:= R.CallerLine;
    end;
end;

procedure TDLCrFindCallersSiteLineTest.FixtureControl(const pArm, pName, pCaller, pTag, pConf, pMode: string);  // dl:ok unused-parameter@50c7 -- REVIEWED 2026-12-03 DTEST1a-3: fixture routine shaped like the engine API under test; the parameters are part of the call shape being resolved
begin
  var Site: Integer:= TG3.LineOf(FUnit, '// SITE-' + pTag);
  var Decl: Integer:= TG3.LineOf(FUnit, '// DECL-' + pTag);
  Assert.AreNotEqual(Site, Decl, pArm + ': declaration line equals site line');
end;

procedure TDLCrFindCallersSiteLineTest.JsonOneRow(const pArm, pName, pCaller, pTag, pConf, pMode: string);  // dl:ok unused-parameter@90eb -- REVIEWED 2026-12-03 DTEST1a-3: fixture routine shaped like the engine API under test; the parameters are part of the call shape being resolved
begin
  var L, CL, N: Integer;
  Pick(pName, pCaller, pConf, pMode, L, CL, N);
  Assert.AreEqual(1, N, pArm + ': matching rows for ' + pCaller);
end;

procedure TDLCrFindCallersSiteLineTest.JsonLineIsSite(const pArm, pName, pCaller, pTag, pConf, pMode: string);
begin
  var L, CL, N: Integer;
  Pick(pName, pCaller, pConf, pMode, L, CL, N);
  // The old runner checked the line only when exactly one row matched (the row count is its own check).
  if N = 1 then
    Assert.AreEqual(TG3.LineOf(FUnit, '// SITE-' + pTag), L, pArm + ': line is not the SITE line')
  else
    Assert.Fail(pArm + ': no unique row (rows=' + IntToStr(N) + ')');
end;

procedure TDLCrFindCallersSiteLineTest.JsonCallerLineIsDecl(const pArm, pName, pCaller, pTag, pConf, pMode: string);  // dl:ok duplicate-code@7859 -- REVIEWED 2026-12-03 DTEST1a-3: fixture/test scaffolding repeated per twin on purpose; each twin stays standalone like its old runner
begin
  var L, CL, N: Integer;
  Pick(pName, pCaller, pConf, pMode, L, CL, N);
  if N = 1 then
    Assert.AreEqual(TG3.LineOf(FUnit, '// DECL-' + pTag), CL, pArm + ': caller_line is not the declaration line')
  else
    Assert.Fail(pArm + ': no unique row (rows=' + IntToStr(N) + ')');
end;

procedure TDLCrFindCallersSiteLineTest.TextPrintsSiteLine(const pArm, pName, pCaller, pTag, pConf, pMode: string);  // dl:ok unused-parameter@8da5 -- REVIEWED 2026-12-03 DTEST1a-3: fixture routine shaped like the engine API under test; the parameters are part of the call shape being resolved
begin
  var Site: Integer:= TG3.LineOf(FUnit, '// SITE-' + pTag);
  var Txt: string:= TDLEngine.Run(['query', 'find-callers', '--name', pName, '--resolved', '--db', FDb], FWork).StdOut;
  // The text form names the full path; any directory prefix is accepted.
  var Pat: string:= TRegEx.Escape(pCaller) + '\s+\((?:[^()]*[\\/])?uSiteLine\.pas:' + IntToStr(Site) + '\)';
  Assert.IsTrue(TRegEx.IsMatch(Txt, Pat), pArm + ': got: ' + Txt.Trim);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrFindCallersSiteLineTest);

end.
