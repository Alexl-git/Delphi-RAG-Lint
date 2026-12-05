unit DLT.T2c2.ContextTypeBodyCap;

/// <summary>`context` on a big TYPE under --max-body-tokens: bodies are cut by cap (in-type callers beat size), the cut
/// ones are listed under ## Omitted bodies with their line range, the class-decl chunk is dropped, a focus
/// word keeps its body, json carries body_cap / bodies_omitted / omitted_bodies; --max-body-tokens 0, a
/// MEMBER target and a small type are never cut.</summary>
/// <remarks>Twin of tests\autotest\run_context_type_body_cap.ps1 (11 checks -> 11 tests, same expectations;
/// the generated routine bodies come from TC2.CapImpl). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_type_body_cap.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextTypeBodyCapTest = class
  strict private
    FDb: string;
    FCapped: string;
    FFocus: string;
    FJson: string;
    FUncapped: string;
    FMember: string;
    FSmall: string;
  public
    /// <summary>Writes and indexes the fixture and builds the six bundles.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>T1 the cap engages: ## Omitted bodies plus the cap note.</summary>
    [Test] procedure CapEngages;
    /// <summary>T2 in-type callers beat size: Helper and Alpha kept, Beta dropped.</summary>
    [Test] procedure InTypeCallersBeatSize;
    /// <summary>T3 the omitted list names the header and a line range.</summary>
    [Test] procedure OmittedListNamesHeaderAndRange;
    /// <summary>T4 the class-decl chunk is dropped while capped.</summary>
    [Test] procedure ClassDeclChunkDropped;
    /// <summary>T5 a focus word keeps that body past the cap.</summary>
    [Test] procedure FocusWordKeepsBody;
    /// <summary>C4 CONTROL the focus phrase still resolves the type.</summary>
    [Test] procedure FocusPhraseResolvesType;
    /// <summary>T6 json carries the body-cap keys.</summary>
    [Test] procedure JsonCarriesBodyCapKeys;
    /// <summary>C1 CONTROL --max-body-tokens 0 restores every body and the class-decl chunk.</summary>
    [Test] procedure ZeroCapRestoresEverything;
    /// <summary>C2 CONTROL a member target is never cut.</summary>
    [Test] procedure MemberTargetNeverCut;
    /// <summary>C3 CONTROL a small type is unchanged under the default cap.</summary>
    [Test] procedure SmallTypeUnchanged;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T2c2.Common;

const
  HEAD_TEXT = '''
    unit uCap;

    interface

    type
      TBig = class
      private
        FX: Integer;
      public
        procedure Helper;
        procedure Alpha;
        procedure Beta;
        procedure Bulky;
        procedure Focus;
      end;

      TSmall = class
      public
        procedure One;
        procedure Two;
      end;

    implementation


    ''';
  CAP = '350';
  CAP_VALUE = 350;
  OMITTED_BY_CAP = 3;
  OMITTED_LISTED = 4;
  MIN_BODIES = 5;
  MEMBER_CAP = '10';

procedure TDLT2c2ContextTypeBodyCapTest.SetupFixture;  // dl:ok duplicate-code@d6dd -- REVIEWED 2026-12-04 DLINT: parallel test scenarios with the same arrange/run/assert shape, each reading against its own fixture text; a shared helper would move the per-test setup away from the assertion it explains
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextTypeBodyCap', Src);
  TC2.Put(Src, 'uCap.pas', HEAD_TEXT + TC2.CapImpl + #10 + 'end.' + #10);
  FDb:= TPath.Combine(Dir, 'fx.sqlite');
  TC2.Index(Src, FDb, Dir);
  FCapped:= TC2.Ctx(FDb, 'modify uCap.TBig', ['--max-body-tokens', CAP], Dir).StdOut;
  FFocus:= TC2.Ctx(FDb, 'modify uCap.TBig Focus', ['--max-body-tokens', CAP], Dir).StdOut;
  FJson:= TC2.Ctx(FDb, 'modify uCap.TBig', ['--max-body-tokens', CAP], Dir, 'json').StdOut;
  FUncapped:= TC2.Ctx(FDb, 'modify uCap.TBig', ['--max-body-tokens', '0'], Dir).StdOut;
  FMember:= TC2.Ctx(FDb, 'modify uCap.TBig.Bulky', ['--max-body-tokens', MEMBER_CAP], Dir).StdOut;
  FSmall:= TC2.Ctx(FDb, 'modify uCap.TSmall', [], Dir).StdOut;
end;

procedure TDLT2c2ContextTypeBodyCapTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextTypeBodyCapTest.CapEngages;
begin
  var Om: string:= TC2.Section(FCapped, 'Omitted bodies');
  Assert.IsTrue((Om <> '') and TC2.Has(Om, 'omitted by cap 350; rerun with --max-body-tokens 0'), TC2.Flat(FCapped));
end;

procedure TDLT2c2ContextTypeBodyCapTest.InTypeCallersBeatSize;
begin
  var Sl: string:= TC2.Section(FCapped, 'Impl slice');
  Assert.IsTrue(TC2.Has(Sl, 'procedure TBig\.Helper;') and TC2.Has(Sl, 'procedure TBig\.Alpha;') and not TC2.Has(Sl, 'procedure TBig\.Beta;'), TC2.Flat(Sl));
end;

procedure TDLT2c2ContextTypeBodyCapTest.OmittedListNamesHeaderAndRange;
begin
  var Om: string:= TC2.Section(FCapped, 'Omitted bodies');
  Assert.IsTrue(TC2.Has(Om, '`procedure TBig\.Bulky;` -- L\d+-\d+') and TC2.Has(Om, 'procedure TBig\.Beta;') and TC2.Has(Om, 'procedure TBig\.Focus;'), TC2.Flat(Om));
end;

procedure TDLT2c2ContextTypeBodyCapTest.ClassDeclChunkDropped;
begin
  var Sl: string:= TC2.Section(FCapped, 'Impl slice');
  Assert.IsTrue(not TC2.Has(Sl, '--- class-decl ---') and TC2.Has(TC2.Section(FCapped, 'Omitted bodies'), 'class declaration'), TC2.Flat(Sl));
end;

procedure TDLT2c2ContextTypeBodyCapTest.FocusWordKeepsBody;
begin
  var Fs: string:= TC2.Section(FFocus, 'Impl slice');
  Assert.IsTrue(TC2.Has(Fs, 'procedure TBig\.Focus;') and not TC2.Has(Fs, 'procedure TBig\.Bulky;'), TC2.Flat(FFocus));
end;

procedure TDLT2c2ContextTypeBodyCapTest.FocusPhraseResolvesType;
begin
  Assert.IsTrue(TC2.Has(FFocus, '# Context bundle: modify uCap\.TBig\s*\n'), TC2.Head(FFocus));
end;

procedure TDLT2c2ContextTypeBodyCapTest.JsonCarriesBodyCapKeys;
begin
  var O: TJSONObject:= TC2.Json(FJson);
  try
    Assert.IsNotNull(O, 'json parses: ' + TC2.Head(FJson));
    var Cap, Omitted: Integer;
    Assert.IsTrue(O.TryGetValue<Integer>('body_cap', Cap) and (Cap = CAP_VALUE), 'body_cap');
    Assert.IsTrue(O.TryGetValue<Integer>('bodies_omitted', Omitted) and (Omitted = OMITTED_BY_CAP), 'bodies_omitted');
    var List: TJSONArray:= O.GetValue<TJSONArray>('omitted_bodies');
    Assert.IsTrue((List <> nil) and (List.Count = OMITTED_LISTED), 'omitted_bodies length');
    var Hits: Integer:= 0;
    for var V: TJSONValue in List do
      if (V.GetValue<string>('signature') = 'procedure TBig.Bulky;') and (V.GetValue<Integer>('start_line') > 0) then
        Inc(Hits);
    Assert.AreEqual(1, Hits, 'the Bulky entry with a start_line');
  finally
    O.Free;
  end;
end;

procedure TDLT2c2ContextTypeBodyCapTest.ZeroCapRestoresEverything;
begin
  var Us: string:= TC2.Section(FUncapped, 'Impl slice');
  Assert.IsTrue((TRegEx.Matches(Us, 'procedure TBig\.\w+;', [roIgnoreCase]).Count >= MIN_BODIES) and TC2.Has(Us, '--- class-decl ---')
    and (TC2.Section(FUncapped, 'Omitted bodies') = ''), TC2.Flat(Us));
end;

procedure TDLT2c2ContextTypeBodyCapTest.MemberTargetNeverCut;
begin
  Assert.IsTrue(TC2.Has(TC2.Section(FMember, 'Impl slice'), 'procedure TBig\.Bulky;') and (TC2.Section(FMember, 'Omitted bodies') = ''), TC2.Flat(FMember));
end;

procedure TDLT2c2ContextTypeBodyCapTest.SmallTypeUnchanged;
begin
  var Sl: string:= TC2.Section(FSmall, 'Impl slice');
  Assert.IsTrue(TC2.Has(Sl, 'procedure TSmall\.Two;') and TC2.Has(Sl, '--- class-decl ---') and (TC2.Section(FSmall, 'Omitted bodies') = ''), TC2.Flat(FSmall));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextTypeBodyCapTest);

end.
