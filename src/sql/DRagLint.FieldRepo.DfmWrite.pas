unit DRagLint.FieldRepo.DfmWrite;

{ drag-lint 1.54 -- lane TT-DFMWRITE: the byte-level editors of the repository -> DFM text engine (design
  2026-11-22-field-repository-v2-design.md section 9): a text DFM and the published field list of its unit. Both
  record edits against the bytes they were created from; every byte outside an edit is copied unchanged, whatever its
  encoding, line end or indentation. Generated text is 7-bit ASCII and is produced by the RTL itself. Only
  WriteOutputs touches files. }

interface

uses
  System.SysUtils,
  System.Generics.Collections;

type
  /// <summary>Raised when a DFM or unit cannot be edited safely; nothing has been changed then.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.RepoDfmWrite.CheckPlanLine (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.CLI.RepoDfmWrite.SettingPolicy (DRagLint.CLI.RepoDfmWrite.pas), DRagLint.FieldRepo.DfmWrite.CheckWritable (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.DfmEditorBlock (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.DfmTextToBinary (DRagLint.FieldRepo.DfmWrite.pas) (+43 more)</para>
  /// <para>Used in units: DRagLint.CLI.RepoDfmWrite, DRagLint.FieldRepo.Check, DRagLint.FieldRepo.DfmReadPlan, DRagLint.FieldRepo.DfmWrite, DRagLint.FieldRepo.DfmWritePlan, DRagLint.FieldRepo.EventGen, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.GridCopy, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.GridWriteProps, DRagLint.FieldRepo.LookupLocal, DRagLint.Refactor.DfmValueEdit, DRagLint.Refactor.DmSplitApply, DRagLint.Refactor.FontReplace</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  EDfmWriteError = class(Exception);

  /// <summary>A named refusal of the DFM writer: the edit is one it will not make, and nothing has been recorded.</summary>
  /// <remarks>2.2 D06. Codes: inherited-object, root-object, move-into-self, name-taken, encoding-mismatch,
  /// subtree-indent, binary-header, binary-roundtrip. Callers that catch EDfmWriteError catch it too.</remarks>
  EDfmWriteRefusal = class(EDfmWriteError)
  strict private
    FCode: string;
  public
    /// <summary>Creates the refusal; its message is FILE: CODE: TEXT.</summary>
    /// <param name="pFileName">The file it is about.</param>
    /// <param name="pCode">Refusal code (lower case, dash-separated).</param>
    /// <param name="pMessage">Text for the user.</param>
    constructor Create(const pFileName, pCode, pMessage: string);
    /// <summary>The refusal code.</summary>
    property Code: string read FCode;
  end;

  /// <summary>One edit: replace Len bytes at Pos by Text (7-bit ASCII).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Output (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Removed (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.SortedEdits (DRagLint.FieldRepo.DfmWrite.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwEdit = record
    /// <summary>0-based byte offset into the original bytes.</summary>
    Pos: Integer;
    /// <summary>Number of original bytes replaced; 0 = insertion.</summary>
    Len: Integer;
    /// <summary>The new text.</summary>
    Text: string;
  end;

  /// <summary>One property of a DFM object (0-based byte offsets, ends exclusive).</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp (DRagLint.FieldRepo.DfmWrite.pas) (+26 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWrite, DRagLint.FieldRepo.EventUiUse, DRagLint.FieldRepo.GridCopy, DRagLint.FieldRepo.GridRead, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.GridWriteProps</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwProp = record
    /// <summary>Property name as written (dotted for a sub-property).</summary>
    Name: string;
    /// <summary>Start of the name.</summary>
    Start: Integer;
    /// <summary>The byte after the `=`.</summary>
    EqualEnd: Integer;
    /// <summary>The value's bytes.</summary>
    ValueStart: Integer;
    ValueEnd: Integer;
  end;

  /// <summary>One `object` / `inherited` / `inline` block.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas) ?, DRagLint.FieldRepo.DfmWrite.IndexOfProp (DRagLint.FieldRepo.DfmWrite.pas) ?, DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadHeader (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReferencesTo (DRagLint.FieldRepo.DfmWrite.pas) ?, DRagLint.Refactor.DmSplitApply.TSplitBuilder.SplitDfm (DRagLint.Refactor.DmSplitApply.pas) ? (+7 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWrite, DRagLint.FieldRepo.DfmWritePlan, DRagLint.FieldRepo.EventGen, DRagLint.FieldRepo.GridCopy, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.LookupLocal, DRagLint.Refactor.DmSplitApply</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwObject = record
    /// <summary>object, inherited or inline (lower case).</summary>
    Kind: string;
    /// <summary>Component name; '' when the header has none.</summary>
    Name: string;
    /// <summary>Class name.</summary>
    ObjClass: string;
    /// <summary>Index of the enclosing object, -1 for the root.</summary>
    Parent: Integer;
    /// <summary>Start of the header word and end of the header.</summary>
    Start: Integer;
    HeaderEnd: Integer;
    /// <summary>Start of the closing `end` and the byte after it.</summary>
    EndStart: Integer;
    Finish: Integer;
    /// <summary>Own properties in file order (those of child objects and collection items excluded).</summary>
    Props: TArray<TDfmwProp>;
  end;

  /// <summary>One string literal of a DFM property value.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.Strings (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.BindingsIn (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.NamesField (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWrite, DRagLint.FieldRepo.DfmWritePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwString = record
    /// <summary>Index of its object in Objects.</summary>
    ObjectIndex: Integer;
    /// <summary>The object's property; the collection property for a string of an item.</summary>
    Prop: string;
    /// <summary>The property the string belongs to: of the collection item, else the same as Prop.</summary>
    ItemProp: string;
    /// <summary>The decoded string.</summary>
    Text: string;
  end;

  /// <summary>An object block taken out of a DFM by TDfmDocument.ExtractObject, every byte of it kept.</summary>
  /// <remarks>2.2 D06. Text holds one character per byte of the file (bytes above 127 as they are), whole lines from
  /// the header line to the line end after `end`: collections, binary `{ }` data, `&lt;&gt;` lists and the header's
  /// `[n]` order index are bytes like any other.</remarks>
  TDfmwSubtree = record
    /// <summary>object, inline (an inherited block is never extracted).</summary>
    Kind: string;
    /// <summary>Component name.</summary>
    Name: string;
    /// <summary>Class name.</summary>
    ObjClass: string;
    /// <summary>The block's lines, line ends included, one character per byte.</summary>
    Text: string;
    /// <summary>The white space before the header word on its line.</summary>
    Indent: string;
    /// <summary>True when the document it came from is UTF-8 (has a BOM); else its bytes are ANSI.</summary>
    Utf8: Boolean;
    /// <summary>Names the block brings to the form's owner: its own and those of the objects in it, inline frame
    /// contents excluded (a frame owns them).</summary>
    Names: TArray<string>;
  end;

  /// <summary>Byte buffer with recorded edits.</summary>
  /// <remarks>
  /// Not thread-safe. The edits never overlap: Output raises otherwise.
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwBuffer = class
  strict private
    FBytes: TBytes;
    FFileName: string;
    FEdits: TArray<TDfmwEdit>;
    /// <summary><!-- drag-lint:auto sum -->By position; an insertion before a replacement
    /// at the same place, insertions in the order they were recorded.</summary>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TDfmwEdit&gt; -- Observed: Copy(FEdits).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Output (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: Copy</para>
    /// <para>Reads: FEdits</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SortedEdits: TArray<TDfmwEdit>;
  strict protected
    /// <summary>The new text in the notation of the file; here unchanged.</summary>
    /// <param name="pText">The text of an edit, in ASCII.</param>
    /// <returns>The text to write.</returns>
    /// <remarks>The override refuses a letter that the file cannot hold with EDfmWriteRefusal, code-page.</remarks>
    function InNotation(const pText: string): string; virtual;
    /// <param name="pMessage"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->:</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ExtractObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.FindObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild (DRagLint.FieldRepo.DfmWrite.pas) (+19 more)</para>
    /// <para>Calls: System.SysUtils.Exception.Create/1</para>
    /// <para>Reads: FFileName</para>
    /// <para>Directives: noreturn</para>
    /// <seealso cref="System.SysUtils.Exception.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Fail(const pMessage: string); noreturn;
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pLen"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pText"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pByteText"><!-- drag-lint:auto type -->Boolean = False</param>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertObjectText (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor (DRagLint.FieldRepo.DfmWrite.pas) (+5 more)</para>
    /// <para>Calls: Char, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.SysUtils.Trim</para>
    /// <para>Reads: FEdits   Writes: FEdits</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="System.SysUtils.Trim"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Edit(pPos, pLen: Integer; const pText: string; pByteText: Boolean = False);
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ExtractObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor (DRagLint.FieldRepo.DfmWrite.pas) (+5 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength</para>
    /// <para>Reads: FBytes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LineStart(pPos: Integer): Integer;
    /// <summary><!-- drag-lint:auto sum -->The byte after the line end of the line pPos
    /// is on.</summary>
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ExtractObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveProp (DRagLint.FieldRepo.DfmWrite.pas) (+8 more)</para>
    /// <para>Reads: FBytes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function LineEnd(pPos: Integer): Integer;
    /// <param name="pFrom"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pTo"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: True; False.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipString (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Reads: FBytes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsBlank(pFrom, pTo: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Raises unless the text pFrom..pTo has its
    /// lines to itself and the last of them has a line end.</summary>
    /// <param name="pFrom"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pTo"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pWhat"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertPosition (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.RemoveProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor (DRagLint.FieldRepo.DfmWrite.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckWholeLine(pFrom, pTo: Integer; const pWhat: string);
    /// <summary><!-- drag-lint:auto sum -->The line end of the line pPos is on; '' at the
    /// end of the file.</summary>
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod (DRagLint.FieldRepo.DfmWrite.pas) (+2 more)</para>
    /// <para>Calls: Char, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd</para>
    /// <para>Reads: FBytes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function EolAt(pPos: Integer): string;
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: StringOfChar(' ', pPos -
    /// VStart).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertObjectText (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryEditor (DRagLint.FieldRepo.DfmWrite.pas) (+2 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart, StringOfChar</para>
    /// <para>Reads: FBytes</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IndentAt(pPos: Integer): string;
    /// <summary><!-- drag-lint:auto sum -->Bytes as text, one character per byte: offsets
    /// stay valid, only ASCII parts mean something.</summary>
    /// <param name="pFrom"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pTo"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->string</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ExtractObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReferencesTo (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryEditor (DRagLint.FieldRepo.DfmWrite.pas) (+7 more)</para>
    /// <para>Calls: Char</para>
    /// <para>Reads: FBytes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Slice(pFrom, pTo: Integer): string;
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: if StartsWithBytes(FBytes,
    /// UTF8_BOM) then Length(UTF8_BOM).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.StartsWithBytes</para>
    /// <para>Reads: FBytes</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.StartsWithBytes"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function BomLength: Integer;
    property Bytes: TBytes read FBytes;
    property FileName: string read FFileName;
  public
    /// <summary>Takes a reference to the bytes; they are never modified.</summary>
    /// <param name="pBytes">The file's bytes as read from disk.</param>
    /// <param name="pFileName">Name used in messages.</param>
    /// <exception cref="EDfmWriteError">The bytes are UTF-16.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Create (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail</para>
    /// <para>Overridden by: DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Create</para>
    /// <para>constructor</para>
    /// <para>Writes: FBytes, FFileName</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.ClearEdits"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pBytes: TBytes; const pFileName: string);
    /// <summary>The bytes with the recorded edits applied; the original bytes when there are none.</summary>
    /// <returns>New bytes.</returns>
    /// <exception cref="EDfmWriteError">Two edits overlap.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.FileBytes (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.RenderBytes (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.AddItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.OpenForm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.ApplyEventGen (DRagLint.FieldRepo.EventGen.pas) (+5 more)</para>
    /// <para>Calls: Copy, DRagLint.FieldRepo.DfmWrite.OneBytePerChar, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.SortedEdits, System.Classes.TBytesStream.Create, System.Classes.TStream.GetSize, System.Classes.TStream.WriteBuffer/2, System.Classes.TStream.WriteBuffer/3</para>
    /// <para>Returns: FBytes; Copy(VOut.Bytes, 0, VOut.Size)</para>
    /// <para>Reads: FEdits, FBytes</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.OneBytePerChar"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.SortedEdits"/>
    /// <seealso cref="System.Classes.TBytesStream.Create"/>
    /// <seealso cref="System.Classes.TStream.GetSize"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Output: TBytes;
    /// <summary>Forgets the recorded edits.</summary>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.AddItem (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
    /// <para>Writes: FEdits</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ClearEdits;
    /// <summary>Whether a recorded replacement covers a byte.</summary>
    /// <param name="pPos">0-based byte offset into the original bytes.</param>
    /// <param name="pAtStart">True: a byte at the very start of a replacement counts as covered; False: only the bytes
    /// after its first one do (an insertion there lands before the removed text, not in it).</param>
    /// <returns>True when a recorded edit with Len above 0 covers pPos.</returns>
    function Removed(pPos: Integer; pAtStart: Boolean): Boolean;
  end;

  /// <summary>A text DFM.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.CalcOrderCheck.CalcHandlersOf (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.CalcOrderCheck.CalcOrderIssues (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.DfmWritePlan.CheckDfm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.RenderBytes (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.AddModule (DRagLint.FieldRepo.DfmWritePlan.pas) (+64 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.CalcOrderCheck, DRagLint.FieldRepo.DfmWritePlan, DRagLint.FieldRepo.EventGen, DRagLint.FieldRepo.EventUiUse, DRagLint.FieldRepo.GridCopy, DRagLint.FieldRepo.GridRead, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.GridWriteProps, DRagLint.FieldRepo.LookupLocal, DRagLint.FieldRepo.LookupSource, DRagLint.Refactor.DmSplitApply</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmDocument = class(TDfmwBuffer)  // dl:ok high-response@3b22 -- REVIEWED 2026-11-24 INT-W2: byte-exact document: reader, editor and writer share one buffer
  strict private
    FObjects: TArray<TDfmwObject>;
    FUtf8: Boolean;
    FStrings: TArray<TDfmwString>; // made by the first call of Strings
    FPage: TEncoding;       { the declared page of the file; nil = none }
    FHasByteCodes: Boolean; { a form of Delphi 2007 or older: #128 to #255 are bytes of FPage }
    FPos: Integer;
    FBinaryHeader: TBytes;
    FBinaryBytes: TBytes;
    FIsBinary: Boolean;
    /// <summary>The string a literal of this form stands for.</summary>
    /// <param name="pSource">The literal, one character a byte.</param>
    /// <returns>The text.</returns>
    function TextOfLiteral(const pSource: string): string;
    /// <summary>Index of the last object inside an object.</summary>
    /// <param name="pObject">Index in FObjects.</param>
    /// <returns>The last index whose block lies inside pObject's; pObject itself when it has none.</returns>
    function LastInside(pObject: Integer): Integer;
    /// <summary>Whether an inline frame owns an object.</summary>
    /// <param name="pObject">Index in FObjects.</param>
    /// <param name="pTop">Where the walk up the parents stops (included); -1 = the root.</param>
    /// <returns>True when an inline object encloses pObject (pObject itself not counted), up to and including pTop.</returns>
    function InFrame(pObject, pTop: Integer): Boolean;
    /// <summary>Raises EDfmWriteRefusal with the file name in the message.</summary>
    /// <param name="pCode">Refusal code.</param>
    /// <param name="pMessage">Text for the user.</param>
    /// <exception cref="EDfmWriteRefusal">Always.</exception>
    procedure Refuse(const pCode, pMessage: string); noreturn;
  strict protected
    /// <summary>In a form of Delphi 2007 or older a letter becomes the bytes of the page.</summary>
    /// <param name="pText">The text of an edit, in ASCII.</param>
    /// <returns>The text to write.</returns>
    /// <exception cref="EDfmWriteRefusal">code-page: the page does not have a letter of it.</exception>
    function InNotation(const pText: string): string; override;
  strict private
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadHeader, DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadProp, DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 10 (cyclomatic, outer body), 32 lines (full implementation)</para>
    /// <para>Reads: FPos, FObjects   Writes: FPos, FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadHeader"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadProp"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Parse;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadHeader (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Reads: FPos   Writes: FPos</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.CreateAny"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SkipBlanks;
    /// <param name="pChar"><!-- drag-lint:auto type -->Char</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: (FPos &lt; Length(Bytes)) and
    /// (Bytes[FPos] = Ord(pChar)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadHeader (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadProp (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord (DRagLint.FieldRepo.DfmWrite.pas) (+3 more)</para>
    /// <para>Reads: FPos</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.CreateAny"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ExtractObject"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function At(pChar: Char): Boolean;
    /// <summary><!-- drag-lint:auto sum -->A dotted identifier or a number; '' when the
    /// next byte starts none.</summary>
    /// <returns><!-- drag-lint:auto -->string -- Observed: Slice(VStart, FPos).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadHeader (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.IsWordByte, DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice</para>
    /// <para>Reads: FPos   Writes: FPos</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IsWordByte"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadWord: string;
    /// <param name="pKind"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pStart"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pParent"><!-- drag-lint:auto type -->Integer</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: Default, DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipList, System.SysUtils.LowerCase/1</para>
    /// <para>Reads: FPos, FObjects   Writes: FPos, FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipList"/>
    /// <seealso cref="System.SysUtils.LowerCase"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReadHeader(const pKind: string; pStart, pParent: Integer);
    /// <param name="pName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pStart"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pOwner"><!-- drag-lint:auto type -->Integer</param>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipValue, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.SysUtils.IntToStr/1</para>
    /// <para>Reads: FPos, FObjects   Writes: FPos, FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipValue"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure ReadProp(const pName: string; pStart, pOwner: Integer);
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadProp (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: Char, DRagLint.FieldRepo.DfmWrite.CloserOf, DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipList, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail</para>
    /// <para>Reads: FPos   Writes: FPos</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.CloserOf"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipList"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SkipValue;
    /// <summary><!-- drag-lint:auto sum -->A string value: quoted runs, #nnn and ` + `
    /// continuations.</summary>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipList (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipValue (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail</para>
    /// <para>Reads: FPos   Writes: FPos</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SkipQuoted;
    /// <summary><!-- drag-lint:auto sum -->From after the opening bracket to the byte
    /// after the closing one.</summary>
    /// <param name="pClose"><!-- drag-lint:auto type -->Char</param>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadHeader (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipList (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipValue (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: Char, DRagLint.FieldRepo.DfmWrite.CloserOf, DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipList, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail</para>
    /// <para>Reads: FPos   Writes: FPos</para>
    /// <para>Recursive</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.CloserOf"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SkipList(pClose: Char);
    /// <summary><!-- drag-lint:auto sum -->The strings of one property; a word before `=`
    /// names the property of a collection item.</summary>
    /// <param name="pObject"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pProp"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pList"><!-- drag-lint:auto type -->TList&lt;TDfmwString&gt;</param>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.Strings (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.DecodeLiteral, DRagLint.FieldRepo.DfmWrite.TDfmDocument.At, DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks, DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, System.Generics.Collections.TList.Add</para>
    /// <para>Reads: FObjects, FPos, FUtf8   Writes: FPos</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.DecodeLiteral"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ReadWord"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipBlanks"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.SkipQuoted"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CollectStrings(pObject, pProp: Integer; pList: TList<TDfmwString>);
    /// <summary><!-- drag-lint:auto sum -->Start of the line before which a new property
    /// goes.</summary>
    /// <param name="pObject"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pName"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pOrder"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: LineEnd(VAfterEnd).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetProp (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.StreamRank, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.StreamRank"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function InsertPosition(pObject: Integer; const pName: string; const pOrder: TArray<string>): Integer;
    /// <summary><!-- drag-lint:auto sum -->Start of the line before which a new child
    /// goes.</summary>
    /// <param name="pParent"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pSiblings"><!-- drag-lint:auto type -->const TArray&lt;string&gt;</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed:
    /// LineEnd(FObjects[VLast].Finish); LineStart(VNext).</returns>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertChild (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertObjectText (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart, System.StrUtils.MatchText</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ChildInsertPosition(pParent: Integer; const pSiblings: TArray<string>): Integer;
  public
    /// <summary>Parses a text DFM.</summary>
    /// <param name="pBytes">The file's bytes.</param>
    /// <param name="pFileName">Name used in messages.</param>
    /// <param name="pPath">The full path, which decides the code page; '' = pFileName is it.</param>
    /// <exception cref="EDfmWriteError">A binary DFM, a text the RTL cannot convert to binary, or one this reader does
    /// not understand.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.CalcOrderCheck.CalcHandlersOf (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.CalcOrderCheck.CalcOrderIssues (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.CreateAny (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.CheckDfm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.RenderBytes (DRagLint.FieldRepo.DfmWritePlan.pas) (+15 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmTextToBinary, DRagLint.FieldRepo.DfmWrite.IsBinaryDfm, DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.SysUtils.Exception.Create/1</para>
    /// <para>Overrides: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create</para>
    /// <para>constructor</para>
    /// <para>Writes: FUtf8</para>
    /// <para>Catches: EDfmWriteError (swallowed)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmTextToBinary"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IsBinaryDfm"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.Parse"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pBytes: TBytes; const pFileName: string; const pPath: string = '');
    /// <summary>New text in the notation of this form, to be joined with text the form has already.</summary>
    /// <param name="pText">New text in ASCII, its letters as numbers of characters.</param>
    /// <returns>The text for SetProp with pByteText.</returns>
    /// <exception cref="EDfmWriteRefusal">code-page: the page of an old form does not have a letter of it.</exception>
    function NewText(const pText: string): string;
    /// <summary>Finds a component.</summary>
    /// <param name="pName">Component name (case-insensitive).</param>
    /// <param name="pParentName">Name of the enclosing object, '' = any.</param>
    /// <returns>Its index in Objects, -1 = none.</returns>
    /// <exception cref="EDfmWriteError">More than one component matches (an inline frame may repeat a name).</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.CalcOrderCheck.CalcOrderIssues (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.CheckDfm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.IsOwn (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.NewComponentName (DRagLint.FieldRepo.DfmWritePlan.pas) (+27 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.SysUtils.SameText/2</para>
    /// <para>Returns: -1; VI</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindObject(const pName, pParentName: string): Integer;
    /// <summary>Text of a property value: the decoded string of a string literal, else the value as written.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pName">Property name (case-insensitive).</param>
    /// <param name="pText">Receives the text; '' when absent.</param>
    /// <returns>True when the object's block states the property.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.CalcOrderCheck.CalcHandlersOf (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.CalcOrderCheck.CalcOrderIssues (DRagLint.FieldRepo.CalcOrderCheck.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryEditor (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.CheckDfm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.BoundItems (DRagLint.FieldRepo.DfmWritePlan.pas) (+24 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.DecodeLiteral, DRagLint.FieldRepo.DfmWrite.IndexOfProp, DRagLint.FieldRepo.DfmWrite.IsStringLiteral, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice</para>
    /// <para>Returns: VIdx &gt;= 0</para>
    /// <para>Reads: FObjects, FUtf8</para>
    /// <para>Mutates: pText (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.DecodeLiteral"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IndexOfProp"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IsStringLiteral"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TryProp(pObject: Integer; const pName: string; out pText: string): Boolean;
    /// <summary>Records: give a property a value (added when the block does not state it).</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pName">Property name.</param>
    /// <param name="pLiteral">DFM text of the value, lines separated by CRLF, as DfmStringLiteral returns it.</param>
    /// <param name="pOrder">Property names in streaming order; an added property goes where the IDE would write it, a
    /// name not in the list after all others.</param>
    /// <param name="pByteText">True when pLiteral holds one BYTE per character, bytes above 127 included (old DFM text read
    /// back as it is, a TDBGrid Columns value): such characters are written as the byte they are. False (default): the literal
    /// must be 7-bit ASCII, as DfmStringLiteral returns it.</param>
    /// <exception cref="EDfmWriteError">The neighbouring text is not one property per line.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.ApplyKind (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.ApplyEventGen (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.GridCopy.ApplyGridCopy (DRagLint.FieldRepo.GridCopy.pas), DRagLint.FieldRepo.GridWrite.AddPlacementObjects (DRagLint.FieldRepo.GridWrite.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.IndexOfProp, DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertPosition, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IndexOfProp"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.InsertPosition"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetProp(pObject: Integer; const pName, pLiteral: string; const pOrder: TArray<string>; pByteText: Boolean = False);
    /// <summary>Records: remove a property's line(s); nothing when the block does not state it.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pName">Property name.</param>
    /// <exception cref="EDfmWriteError">The property shares its line with other text.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.ApplyKind (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridWriteProps.RecordPropEdits (DRagLint.FieldRepo.GridWriteProps.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.IndexOfProp, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IndexOfProp"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RemoveProp(pObject: Integer; const pName: string);
    /// <summary>The in-place editor a DevExpress item (a grid column) states: `PropertiesClassName` and its
    /// `Properties.*` lines.</summary>
    /// <param name="pObject">Index in Objects; any other value = no editor.</param>
    /// <param name="pClassName">Receives the class name without the quotes; '' when the block states none.</param>
    /// <param name="pProperties">Receives the `Properties.*` lines in the form of TFrGridColumn.Properties (file
    /// order, CRLF between lines, the indentation of the property removed from every line of its value, no blanks at
    /// a line end, no CRLF after the last line); '' = none.</param>
    /// <returns>True when the block states PropertiesClassName or a Properties.* line.</returns>
    /// <remarks>
    /// Reads the bytes of the file; a recorded change does not show.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.EditorReadsBack (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanGridEditor (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridRead.ReadCxColumns (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.PlanEditorRows (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ReadCxColumns (DRagLint.FieldRepo.GridWrite.pas) (+1 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmEditorText, DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryProp, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, System.StrUtils.StartsText, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Split/1, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.Substring/1</para>
    /// <para>Returns: False; TryProp(pObject, PROP_EDITOR_CLASS, pClassName); True</para>
    /// <para>Reads: FObjects</para>
    /// <para>Mutates: pClassName (out), pProperties (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmEditorText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryProp"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="System.StrUtils.StartsText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TryEditor(pObject: Integer; out pClassName, pProperties: string): Boolean;
    /// <summary>Records: give a DevExpress item this in-place editor in place of the one it states.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pClassName">Editor properties class (an identifier); '' with no pProperties = state no editor.</param>
    /// <param name="pProperties">The `Properties.*` lines as TryEditor gives them (CRLF or LF between lines).</param>
    /// <exception cref="EDfmWriteError">pObject is no index in Objects; pClassName is not an identifier; lines without a
    /// class; a line that is neither a `Properties.NAME =` line nor an indented line of the value before it; a stated
    /// editor line that shares its line with other text.</exception>
    /// <remarks>
    /// The stated PropertiesClassName and Properties.* lines go; the new lines take the place of the first of
    /// them, else they follow Tag, Caption, AlternateCaption and DataBinding.* (where the IDE writes them), with the
    /// class name first: the form reader needs the class before its properties. No other byte changes.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridWriteProps.RecordPropEdits (DRagLint.FieldRepo.GridWriteProps.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmEditorBlock, DRagLint.FieldRepo.DfmWrite.IsEditorProp, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart, System.StrUtils.MatchText, System.StrUtils.StartsText, System.SysUtils.IntToStr/1</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 48 lines (full implementation)</para>
    /// <para>Reads: FObjects</para>
    /// <para>Catches: EDfmWriteError (swallowed)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmEditorBlock"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IsEditorProp"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure SetEditor(pObject: Integer; const pClassName, pProperties: string);
    /// <summary>Records: add a child object.</summary>
    /// <param name="pParent">Index of the parent in Objects.</param>
    /// <param name="pBlock">Lines of the block, indented relative to the block (DfmBlockOfStream).</param>
    /// <param name="pSiblings">Component names; the block goes after the last child among them, else before the first
    /// child, else before the parent's `end`.</param>
    /// <exception cref="EDfmWriteError">The neighbouring text is not line-structured.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridCopy.InsertColumns (DRagLint.FieldRepo.GridCopy.pas), DRagLint.FieldRepo.GridWrite.AddPlacementObjects (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.ApplyGridWrite (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.LookupLocal.PlanOf (DRagLint.FieldRepo.LookupLocal.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure InsertChild(pParent: Integer; const pBlock, pSiblings: TArray<string>);
    /// <summary>Records: another class for an object (its header line).</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <param name="pClass">The new class name.</param>
    /// <exception cref="EDfmWriteError">The header line does not state a class.</exception>
    procedure SetObjectClass(pObject: Integer; const pClass: string);
    /// <summary>Records: remove an object with everything in it.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <exception cref="EDfmWriteError">Its first or last line holds other text.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.ExtractObject (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RemoveObject(pObject: Integer);
    /// <summary>Opens a text or a binary DFM for editing.</summary>
    /// <param name="pBytes">The file's bytes: a text DFM, a bare `TPF0` stream or one behind a resource header.</param>
    /// <param name="pFileName">Name used in messages.</param>
    /// <param name="pPath">The full path, which decides the code page; '' = pFileName is it.</param>
    /// <exception cref="EDfmWriteRefusal">binary-header: the resource header does not state the size of the stream
    /// after it; binary-roundtrip: the RTL text of the stream does not convert back to the same bytes, so a write could
    /// change bytes nobody edited.</exception>
    /// <exception cref="EDfmWriteError">As Create for a text DFM; a binary stream the RTL cannot read.</exception>
    /// <remarks>2.2 D06. A binary DFM is edited as the text ObjectBinaryToText gives (7-bit ASCII, a UTF-8 BOM when a
    /// name is not ASCII); FileBytes writes it back binary behind the same header.</remarks>
    constructor CreateAny(const pBytes: TBytes; const pFileName: string; const pPath: string = '');
    /// <summary>Records: take an object block out (as RemoveObject) and give its bytes.</summary>
    /// <param name="pObject">Index in Objects.</param>
    /// <returns>The block, for InsertObjectText into this or another document.</returns>
    /// <exception cref="EDfmWriteRefusal">inherited-object: the block is `inherited` (its object belongs to the
    /// ancestor form, so a move would write a broken form); root-object: pObject is the root.</exception>
    /// <exception cref="EDfmWriteError">pObject is no index in Objects; its first or last line holds other text.</exception>
    /// <remarks>2.2 D06. Nothing is recorded when it raises. Parsing and Objects are unchanged by the record: indices
    /// stay valid for further edits of the same bytes.</remarks>
    function ExtractObject(pObject: Integer): TDfmwSubtree;
    /// <summary>Records: insert an extracted block as a child of an object.</summary>
    /// <param name="pParent">Index of the new parent in Objects.</param>
    /// <param name="pSubtree">A block from ExtractObject of this or another document.</param>
    /// <param name="pSiblings">As InsertChild: the block goes after the last child among them, else before the first
    /// child, else before the parent's `end`.</param>
    /// <exception cref="EDfmWriteRefusal">move-into-self: the place is inside a block this document gives away;
    /// name-taken: a name the block brings is a component of this form already (one this document gives away
    /// excluded); encoding-mismatch: the block has bytes above 127 and the two documents differ in UTF-8 / ANSI;
    /// subtree-indent: the block must change depth and one of its lines does not start with its indentation.</exception>
    /// <exception cref="EDfmWriteError">pParent is no index in Objects; the neighbouring text is not line-structured.</exception>
    /// <remarks>2.2 D06. At the block's own depth its bytes are written as they are; at another depth every line's
    /// leading indentation changes by the difference and nothing else does.</remarks>
    procedure InsertObjectText(pParent: Integer; const pSubtree: TDfmwSubtree; const pSiblings: TArray<string>);
    /// <summary>The bytes to write in the file's own format: Output for a text DFM, Output converted by the RTL behind
    /// the original header (its size updated) for a binary one.</summary>
    /// <returns>The file's new bytes; the original bytes when nothing was recorded.</returns>
    /// <exception cref="EDfmWriteError">The edited text does not convert to binary.</exception>
    function FileBytes: TBytes;
    /// <summary>True when the document was opened from a binary DFM (CreateAny).</summary>
    property IsBinary: Boolean read FIsBinary;
    /// <summary>Properties (collection items included) whose value names a component outside a string.</summary>
    /// <param name="pName">Component name.</param>
    /// <returns>`Component.Property` per reference, the component's own properties excluded.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.DeleteBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.ItemDeleteReason (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, System.StrUtils.ContainsText, System.StrUtils.MatchText, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Split/1</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="System.StrUtils.ContainsText"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Split"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReferencesTo(const pName: string): TArray<string>;
    /// <summary>A name of the form as characters.</summary>
    /// <param name="pName">A name as Objects has it: one character per byte of the file.</param>
    /// <returns>The name decoded as the form reader does: UTF-8 behind a BOM, else the declared page, else the page of this PC.</returns>
    function NameText(const pName: string): string;
    /// <summary>Whether the letters outside ASCII of this form are certain.</summary>
    /// <returns>True with a BOM or a declared code page; False for a form that is read with the page of this PC.</returns>
    function LettersAreKnown: Boolean;
    /// <summary>Every string of every property (collection items and string lists included; a string list gives one
    /// entry per line).</summary>
    /// <returns>The strings in file order; binary data is not searched.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.BindingsIn (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray</para>
    /// <para>Returns: VList.ToArray</para>
    /// <para>Reads: FObjects</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.CollectStrings"/>
    /// <seealso cref="System.Generics.Collections.TList.Create"/>
    /// <seealso cref="System.Generics.Collections.TList.ToArray"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.At"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmDocument.ChildInsertPosition"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Strings: TArray<TDfmwString>;
    /// <summary>Every object, parents before children, in file order.</summary>
    property Objects: TArray<TDfmwObject> read FObjects;
  end;

  /// <summary>One identifier, symbol or string literal of a unit.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConditionsAt (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsSafePlace (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.UsesAny (DRagLint.FieldRepo.DfmWrite.pas) (+2 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWrite</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwToken = record
    /// <summary>The text as written.</summary>
    Text: string;
    /// <summary>0-based byte offset; Pos + Len = end.</summary>
    Pos: Integer;
    Len: Integer;
  end;

  /// <summary>A published field declaration `Name: TClass;`.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas) ?, DRagLint.FieldRepo.DfmWrite.IndexOfDecl (DRagLint.FieldRepo.DfmWrite.pas) ?, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Declarations (DRagLint.FieldRepo.DfmWrite.pas) ?, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadDecl (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection (DRagLint.FieldRepo.DfmWrite.pas) ? (+4 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWrite, DRagLint.FieldRepo.DfmWritePlan</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwDecl = record
    /// <summary>Field name and class.</summary>
    Name: string;
    DeclClass: string;
    /// <summary>First byte of the declaration and the byte after its `;`.</summary>
    Start: Integer;
    Finish: Integer;
    /// <summary>True for a name of a list `A, B: T;`.</summary>
    Grouped: Boolean;
  end;

  /// <summary>The unit of a form: only its component declarations are edited.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.FieldRepo.DfmWritePlan.CheckUnit (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.RenderBytes (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.OpenForm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.ApplyEventGen (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.CheckUnit (DRagLint.FieldRepo.EventGen.pas) (+12 more)</para>
  /// <para>Used in units: DRagLint.FieldRepo.DfmWritePlan, DRagLint.FieldRepo.EventGen, DRagLint.FieldRepo.GridCopy, DRagLint.FieldRepo.GridWrite, DRagLint.FieldRepo.LookupLocal</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmUnitDocument = class(TDfmwBuffer)
  strict private
    FTokens: TArray<TDfmwToken>;
    FComments: TArray<TDfmwToken>; // directives included
    FConditionals: TArray<TDfmwToken>; // Text = IFDEF, ELSE, ENDIF, ...
    FPage: TEncoding;       { how the bytes above 127 are read; nil = there are none }
    FLettersKnown: Boolean; { nothing about FPage is a guess }
    function HasName(const pToken, pName, pSkeleton: string): Boolean;
    function EndOfLiteral(pFirst: Integer): Integer;
    function LiteralText(pFirst, pLast: Integer; pDecoded: Boolean): string;
    function CountName(const pName, pSkeleton: string): Integer;
    /// <summary><!-- drag-lint:auto sum -->IFDEF of the directive that starts at pStart;
    /// '' for a comment.</summary>
    /// <param name="pStart"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: ''; Slice(VWord + 1,
    /// SkipWord(VWord + 1)).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipWord, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipWord"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function DirectiveWord(pStart: Integer): string;
    /// <summary><!-- drag-lint:auto sum -->The conditional branches that are open at a
    /// position, one `start:branch` each.</summary>
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->string -- Observed: string.Join(' ', VOpen).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsSafePlace (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: System.StrUtils.MatchText, System.SysUtils.IntToStr/1, System.SysUtils.TStringHelper.Join/2</para>
    /// <para>Reads: FConditionals</para>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.IntToStr"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Join"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ConditionsAt(pPos: Integer): string;
    /// <summary><!-- drag-lint:auto sum -->True when a line at pPos is compiled whenever
    /// the class header and the end of its published section are.</summary>
    /// <param name="pHeader"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pStop"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: False; (ConditionsAt(pPos) =
    /// VHeader) and (ConditionsAt(pStop) = VHeader).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConditionsAt</para>
    /// <para>Reads: FComments</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConditionsAt"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsSafePlace(pHeader, pStop, pPos: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The component declarations; pHeader = index of
    /// the `class` token, pStop = position of the first token after them.</summary>
    /// <param name="pClass"><!-- drag-lint:auto type -->const string</param>
    /// <param name="pHeader"><!-- drag-lint:auto type -->out Integer</param>
    /// <param name="pStop"><!-- drag-lint:auto type -->out Integer</param>
    /// <returns><!-- drag-lint:auto -->TArray&lt;TDfmwDecl&gt; -- Observed: nil.</returns>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Declarations (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.FindClassHeader, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadDecl, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
    /// <para>Reads: FTokens</para>
    /// <para>Mutates: pStop (out), pHeader (out)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.FindClassHeader"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadDecl"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadSection(const pClass: string; out pHeader, pStop: Integer): TArray<TDfmwDecl>;
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Create (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.DirectiveWord, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipComment, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipString, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipWord, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, System.Generics.Collections.TList.Add, System.Generics.Collections.TList.Create/0, System.Generics.Collections.TList.ToArray, System.StrUtils.MatchText</para>
    /// <para>Reads: FConditionals   Writes: FConditionals, FTokens, FComments</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.DirectiveWord"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipComment"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipString"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.SkipWord"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.BomLength"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Tokenize;
    /// <summary><!-- drag-lint:auto sum -->Moves pPos over a comment or directive that
    /// starts there.</summary>
    /// <param name="pPos"><!-- drag-lint:auto type -->var Integer</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 23 lines (full implementation)</para>
    /// <para>Mutates: pPos (var)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SkipComment(var pPos: Integer): Boolean;
    /// <summary><!-- drag-lint:auto sum -->The byte after the string literal at pPos (a
    /// multi-line literal starts with three or more quotes at a line end).</summary>
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, Odd, StringOfChar, System.SysUtils.TStringHelper.StartsWith/1, System.SysUtils.TStringHelper.TrimLeft/0</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 20 lines (full implementation)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <seealso cref="System.SysUtils.TStringHelper.TrimLeft"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SkipString(pPos: Integer): Integer;
    /// <summary><!-- drag-lint:auto sum -->The byte after the identifier or number at
    /// pPos, or after one symbol.</summary>
    /// <param name="pPos"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.DirectiveWord (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.IsWordByte</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IsWordByte"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function SkipWord(pPos: Integer): Integer;
    /// <summary><!-- drag-lint:auto sum -->The kind of reference the token at pIndex (a
    /// string, or the name of a constant) is part of: 0 = none, 1 = a field reference, 2
    /// = a SQL text. The WHOLE expression counts (1.55 review #6): the walk goes back to
    /// the start of the statement, out through every parenthesis and bracket the token is
    /// inside; the first of them that takes field names decides, else the assignment the
    /// expression is the right-hand side of. A parenthesis that closed before the token
    /// is skipped.</summary>
    /// <param name="pIndex"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: STRING_PLAIN;
    /// OpenContext(VI); AssignContext(VI - 1).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.NamesInString (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.OpenContext, System.Math.Min/2, System.StrUtils.MatchText</para>
    /// <para>Complexity: 15 (cyclomatic, outer body), 23 lines (full implementation)</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.OpenContext"/>
    /// <seealso cref="System.Math.Min"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function TokenContext(pIndex: Integer): Integer;
    /// <param name="pOpen"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: STRING_PLAIN; STRING_FIELD;
    /// STRING_SQL.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->What the open parenthesis or bracket at pOpen makes of everything
    /// inside it: an argument list of a call that takes field names, a SQL.Add, or an index after a
    /// name (DataSet['X'], FieldValues['X'], Fields[..]['X']).
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.TokenContext (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsWordToken, System.StrUtils.MatchStr, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 20 lines (full implementation)</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsWordToken"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function OpenContext(pOpen: Integer): Integer;
    /// <param name="pColon"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: STRING_PLAIN; STRING_FIELD;
    /// STRING_SQL.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.TokenContext (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AssignContext(pColon: Integer): Integer;
    /// <param name="pIndex"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: -1; pIndex -
    /// OFFSET_TYPED_CONST; pIndex - OFFSET_CONST.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.NamesInString (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsWordToken</para>
    /// <para>Reads: FTokens</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsWordToken"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ConstName(pIndex, pLast: Integer): Integer;
    /// <param name="pIndex"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->Boolean</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConstName (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.OpenContext (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: System.Math.InRange/3, System.SysUtils.CharInSet/2</para>
    /// <para>Reads: FTokens</para>
    /// <para>Effect-free (proven)</para>
    /// <seealso cref="System.Math.InRange"/>
    /// <seealso cref="System.SysUtils.CharInSet"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function IsWordToken(pIndex: Integer): Boolean;
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: -1; FTokens[VI].Pos;
    /// FTokens[VStack[0]].Pos.</returns>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.StrUtils.MatchStr, System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
    /// <para>Complexity: 24 (cyclomatic, outer body), 44 lines (full implementation)</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="System.StrUtils.MatchStr"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UnitCodeEnd: Integer;
    /// <summary><!-- drag-lint:auto sum -->Index of the `class` token of the class's full
    /// declaration, -1 = none. Raises for a second one.</summary>
    /// <param name="pClass"><!-- drag-lint:auto type -->const string</param>
    /// <returns><!-- drag-lint:auto -->Integer -- Observed: -1; VI + 1.</returns>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, System.SysUtils.SameText/2</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function FindClassHeader(const pClass: string): Integer;
    /// <summary><!-- drag-lint:auto sum -->First token after `class`, `class(TForm,
    /// IFoo)` or `class sealed (...)`.</summary>
    /// <param name="pToken"><!-- drag-lint:auto type -->Integer</param>
    /// <returns><!-- drag-lint:auto type -->Integer</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.UnitCodeEnd (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: System.StrUtils.MatchText</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.CheckLineOfItsOwn"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function AfterAncestors(pToken: Integer): Integer;
    /// <param name="pToken"><!-- drag-lint:auto type -->var Integer</param>
    /// <param name="pDecls"><!-- drag-lint:auto type -->var TArray&lt;TDfmwDecl&gt;</param>
    /// <returns><!-- drag-lint:auto -->Boolean -- Observed: pToken &lt;= High(FTokens).</returns>
    /// <remarks>
    /// <!-- drag-lint:auto -->One `A, B: TType;` at pToken; False at the end of the tokens.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: Default, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Reads: FTokens</para>
    /// <para>Mutates: pToken (var), pDecls (var)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function ReadDecl(var pToken: Integer; var pDecls: TArray<TDfmwDecl>): Boolean;
    /// <summary><!-- drag-lint:auto sum -->Raises when other code is on the lines of
    /// pStart..pFinish; a comment after it may be.</summary>
    /// <param name="pStart"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pFinish"><!-- drag-lint:auto type -->Integer</param>
    /// <param name="pName"><!-- drag-lint:auto type -->const string</param>
    /// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail: :</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField (DRagLint.FieldRepo.DfmWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure CheckLineOfItsOwn(pStart, pFinish: Integer; const pName: string);
  public
    /// <summary>Reads the tokens of a unit (comments, directives and strings are told apart).</summary>
    /// <param name="pBytes">The file's bytes.</param>
    /// <param name="pFileName">Name used in messages.</param>
    /// <exception cref="EDfmWriteError">The bytes are UTF-16.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.CheckUnit (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.RenderBytes (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.OpenForm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.ApplyEventGen (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.CheckUnit (DRagLint.FieldRepo.EventGen.pas) (+5 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create</para>
    /// <para>Overrides: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create</para>
    /// <para>constructor</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Tokenize"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Create"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    constructor Create(const pBytes: TBytes; const pFileName: string);
    /// <summary>Component declarations of a class: the fields before its first method or other visibility.</summary>
    /// <param name="pClass">Class name.</param>
    /// <returns>The declarations in order.</returns>
    /// <exception cref="EDfmWriteError">The unit does not declare the class, or declares it more than once (conditional
    /// compilation).</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.RemoveField (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.CheckUnit (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.DeleteBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.ItemDeleteReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.CheckUnit (DRagLint.FieldRepo.EventGen.pas) (+2 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection</para>
    /// <para>Returns: ReadSection(pClass, VHeader, VStop)</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Declarations(const pClass: string): TArray<TDfmwDecl>;
    /// <summary>True when the interface section uses one of the units.</summary>
    /// <param name="pUnits">Unit names (case-insensitive).</param>
    /// <returns>True when found.</returns>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.EditorLoads (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.InsertBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.MissingUnit (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanDatasetEvent (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.TEventGenPlanner.MissingUnit (DRagLint.FieldRepo.EventGen.pas) (+4 more)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice, System.StrUtils.MatchText, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Trim/0</para>
    /// <para>Returns: False; MatchText(Slice(VNameStart, VToken.Pos).Trim, pUnits)</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Slice"/>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.Trim"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function UsesAny(const pUnits: TArray<string>): Boolean;
    /// <summary>How many times a token occurs in the code (comments excluded).</summary>
    /// <param name="pText">An identifier or a string literal with its quotes (case-insensitive, outside ASCII too).</param>
    /// <returns>The number of tokens.</returns>
    /// <remarks>
    /// A letter outside ASCII is compared as the unit's code page reads it and, for a name taken from a form, byte by byte.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.CheckUnit (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.DeleteBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.ItemDeleteReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.ModuleTargets (DRagLint.FieldRepo.DfmWritePlan.pas) (+8 more)</para>
    /// <para>Calls: System.SysUtils.SameText/2</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AssignContext"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function Mentions(const pText: string): Integer;
    /// <summary>How many times the code may use a component of a form: the question before the component is deleted.</summary>
    /// <param name="pForm">The form that holds the component.</param>
    /// <param name="pName">The name as pForm.Objects has it.</param>
    /// <returns>The number of tokens, the declaration included. Where the code page of the form or of the unit is a guess, a name that differs
    /// only in its letters outside ASCII counts too: better a component that stays than one that is missing.</returns>
    function UsesOf(pForm: TDfmDocument; const pName: string): Integer;
    /// <summary>True when the code of the unit may declare an identifier: as a field, variable, parameter, constant, type,
    /// routine, property or unit.</summary>
    /// <param name="pName">The identifier (case-insensitive).</param>
    /// <returns>False only when every occurrence is a use (or there is none).</returns>
    /// <remarks>
    /// Decided by the neighbouring tokens, so a case label `Name:` counts as a declaration too.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.NewComponentName (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
    /// <para>Calls: System.StrUtils.MatchText, System.SysUtils.SameText/2</para>
    /// <para>Returns: False; True</para>
    /// <para>Complexity: 12 (cyclomatic, outer body), 26 lines (full implementation)</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="System.StrUtils.MatchText"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddField"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AddMethod"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function MayDeclare(const pName: string): Boolean;
    /// <summary>True when a string literal of the code that REFERS to a field has the name as a word: the name alone, an
    /// entry of a list `A;B` or `A:D`, a part of a filter. A reference is a literal anywhere in the argument list of
    /// FieldByName / FindField / Locate / Lookup (a nested call or a concatenation included), anywhere in the value given
    /// to Filter, IndexFieldNames, MasterFields, KeyFields, LookupKeyFields, LookupResultField, ListField, DataField,
    /// FieldName or Sort (`Filter := Format('F > %d', [N])`, `'A;' + 'F'`), an index in square brackets after a name,
    /// `)` or `]` (`DataSet['F']`, `FieldValues['F']`), or a `:name` parameter anywhere in a SQL text (SQL.Add,
    /// SQL.Text). A constant `C = 'F'` or `C: string = 'F'` of the unit counts where its NAME stands in one of those
    /// places.</summary>
    /// <param name="pName">A field name (case-insensitive).</param>
    /// <param name="pLettersKnown">False: the letters of pName outside ASCII are not certain; any such letter in a string of the unit
    /// then counts as theirs.</param>
    /// <returns>True when found.</returns>
    /// <remarks>
    /// 1.55 Q17 B (owner 2026-11-26): any other string (a message, a caption, a log line, a set constructor,
    /// an argument of Format in a message) only has the same word and does not count; 1.54 counted every string. Not
    /// followed: a variable that holds the name (`S := 'F'; FieldByName(S)`), a resourcestring, a constant of another
    /// unit. An index of any other string-keyed property (`Ini.Values['F']`) does count: the unit is not typed here, and
    /// a field delete that is refused once too often is undone by hand, one that breaks at run time is not seen.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.DeleteBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConstName, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.NamesInString.Refers, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.TokenContext, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.StartsWith/1</para>
    /// <para>Returns: False; True</para>
    /// <para>Complexity: 11 (cyclomatic, outer body), 28 lines (full implementation)</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConstName"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.NamesInString.Refers"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.TokenContext"/>
    /// <seealso cref="System.SysUtils.SameText"/>
    /// <seealso cref="System.SysUtils.TStringHelper.StartsWith"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    function NamesInString(const pName: string; pLettersKnown: Boolean = True): Boolean;
    /// <summary>Records: declare a component.</summary>
    /// <param name="pClass">The form class.</param>
    /// <param name="pName">Component name.</param>
    /// <param name="pFieldClass">Component class.</param>
    /// <param name="pAfter">Component names; the line goes after the last declaration among them, else after the last
    /// declaration, else after the class header. A place that a conditional directive compiles away while the rest of
    /// the published section stays, or one inside a comment, is passed over.</param>
    /// <exception cref="EDfmWriteError">The class is missing or declared more than once, the neighbouring line holds
    /// other code, or every place is inside a conditional.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridCopy.InsertColumns (DRagLint.FieldRepo.GridCopy.pas), DRagLint.FieldRepo.GridWrite.AddPlacementObjects (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.ApplyGridWrite (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.LookupLocal.PlanOf (DRagLint.FieldRepo.LookupLocal.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.CheckLineOfItsOwn, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsSafePlace, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, System.StrUtils.MatchText</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.AfterAncestors"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.CheckLineOfItsOwn"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsSafePlace"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddField(const pClass, pName, pFieldClass: string; const pAfter: TArray<string>);
    /// <summary>Records: another class for a declared component.</summary>
    /// <param name="pClass">The form class.</param>
    /// <param name="pName">Component name.</param>
    /// <param name="pOldClass">The class its declaration has to have.</param>
    /// <param name="pNewClass">The new class.</param>
    /// <exception cref="EDfmWriteError">It is not declared, declared with another class (a unit name before it counts), or shares its
    /// type with another component.</exception>
    procedure SetFieldClass(const pClass, pName, pOldClass, pNewClass: string);
    /// <summary>Records: remove a component's declaration.</summary>
    /// <param name="pClass">The form class.</param>
    /// <param name="pName">Component name; nothing happens when it is not declared.</param>
    /// <exception cref="EDfmWriteError">The declaration shares its line or its type with another one.</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.IndexOfDecl, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Declarations, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.IndexOfDecl"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Declarations"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.CheckWholeLine"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure RemoveField(const pClass, pName: string);
    /// <summary>Records: declare and implement a new event handler of the form class.</summary>
    /// <param name="pClass">The form class.</param>
    /// <param name="pName">Method name; no token of the unit may have it yet.</param>
    /// <param name="pParams">Parameter list without the parentheses.</param>
    /// <param name="pBody">Lines between `begin` and `end;`, each ending in a line end (any; they get the unit's).</param>
    /// <exception cref="EDfmWriteError">The class is missing or declared twice, the unit already has the name,
    /// either place is not a line of its own outside a conditional, or the blocks of the unit do not pair up to its
    /// final `end.` (the place of the method cannot be told).</exception>
    /// <remarks>
    /// The declaration goes on a line of its own before the first token after the component declarations
    /// (fields before methods); the method before `initialization`, `finalization`, the `begin` of a unit that ends in
    /// `begin ... end.`, or the final `end.`.
    /// <!-- drag-lint:auto BEGIN -->
    /// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.ApplyItem (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.EventGen.ApplyEventGen (DRagLint.FieldRepo.EventGen.pas), DRagLint.FieldRepo.GridWrite.ApplyGridWrite (DRagLint.FieldRepo.GridWrite.pas)</para>
    /// <para>Calls: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConditionsAt, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsSafePlace, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Mentions, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection, DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.UnitCodeEnd, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Edit, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.EolAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.Fail, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IndentAt, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.IsBlank, DRagLint.FieldRepo.DfmWrite.TDfmwBuffer.LineStart, System.StrUtils.MatchText, System.SysUtils.SameText/2, System.SysUtils.TStringHelper.Replace/2</para>
    /// <para>Complexity: 21 (cyclomatic, outer body), 45 lines (full implementation)</para>
    /// <para>Reads: FTokens</para>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ConditionsAt"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.IsSafePlace"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.Mentions"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.ReadSection"/>
    /// <seealso cref="DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.UnitCodeEnd"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure AddMethod(const pClass, pName, pParams, pBody: string);
  end;

  /// <summary>The new content of one file.</summary>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: DRagLint.CLI.LintRun.FilesOfEdits (DRagLint.CLI.LintRun.pas) ?, DRagLint.CLI.LintRun.FinalizeAndOutput (DRagLint.CLI.LintRun.pas) ?, DRagLint.CLI.LintRun.KeepForUndo (DRagLint.CLI.LintRun.pas) ?, DRagLint.CLI.RepoCalcGen.WriteUnit (DRagLint.CLI.RepoCalcGen.pas) ?, DRagLint.Refactor.LastChange.FilesBefore (DRagLint.Refactor.LastChange.pas) (+47 more)</para>
  /// <para>Used in units: DRagLint.CLI.LintRun, DRagLint.CLI.RepoCalcGen, DRagLint.CLI.RepoEventGen, DRagLint.CLI.RepoGridCopy, DRagLint.CLI.RepoGridWrite, DRagLint.FieldRepo.DfmWrite, DRagLint.FieldRepo.DfmWritePlan, DRagLint.FieldRepo.EventGen, DRagLint.FieldRepo.EventSync, DRagLint.FieldRepo.GridCopy (+8 more)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwOutput = record
    /// <summary>Path.</summary>
    FileName: string;
    /// <summary>The bytes the plan was made from.</summary>
    OldBytes: TBytes;
    /// <summary>The bytes to write.</summary>
    NewBytes: TBytes;
    /// <summary>2.13: the path the file had before a rename of its unit; '' when it kept its name. Read by the undo journal only.</summary>
    WasFile: string;
  end;

  /// <summary>Puts pNew in the place of pFile, which keeps its old content as pBackup (the Windows ReplaceFile).</summary>
  /// <param name="pFile">The file to replace.</param>
  /// <param name="pNew">The complete new file.</param>
  /// <param name="pBackup">Name the old file gets.</param>
  /// <returns>False = failed; the reason is in GetLastError and any of the files may be missing or renamed.</returns>
  /// <remarks>
  /// <!-- drag-lint:auto BEGIN -->
  /// <para>Used by: declaration (DRagLint.FieldRepo.DfmWrite.pas)</para>
  /// <!-- drag-lint:auto END -->
  /// </remarks>
  TDfmwReplaceFile = reference to function(const pFile, pNew, pBackup: string): Boolean;

var
  /// <summary>Test seam: fault injection for WriteOutputs. nil (always, outside the unit tests) = Windows.</summary>
  DfmwReplaceFileHook: TDfmwReplaceFile;  // dl:ok read-never-assigned@d737 -- REVIEWED 2026-11-24 INT-W2: test seam, set by tests/fieldrepo/DfmWriteTests.dpr only

/// <summary>The bytes of a text DFM as a binary DFM, converted by the RTL: proof that Delphi can read the text.</summary>
/// <param name="pText">Text DFM bytes.</param>
/// <returns>Binary DFM bytes.</returns>
/// <exception cref="EDfmWriteError">The RTL refuses the text; its message is kept.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWrite.DfmBinaryFileOf (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.DfmStringLiteral (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.Create (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.CreateAny (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.FileBytes (DRagLint.FieldRepo.DfmWrite.pas) (+7 more)</para>
/// <para>Calls: Copy, System.Classes.ObjectTextToBinary/2, System.Classes.TBytesStream.Create, System.Classes.TStream.GetSize, System.SysUtils.Exception.Create/1, System.SysUtils.Exception.RaiseOuterException</para>
/// <para>Returns: Copy(VOut.Bytes, 0, VOut.Size)</para>
/// <para>Catches: Exception (swallowed)</para>
/// <seealso cref="System.Classes.ObjectTextToBinary"/>
/// <seealso cref="System.Classes.TBytesStream.Create"/>
/// <seealso cref="System.Classes.TStream.GetSize"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.Exception.RaiseOuterException"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmTextToBinary(const pText: TBytes): TBytes;

/// <summary>The bytes of a binary DFM file after an edit of its text form: the resource header of the original with the new
/// size, then the text converted by the RTL.</summary>
/// <param name="pOriginal">The binary file as read; it gives the header.</param>
/// <param name="pText">The edited text form.</param>
/// <param name="pFileName">Name for messages.</param>
/// <returns>The new file.</returns>
/// <exception cref="EDfmWriteRefusal">binary-header: as TDfmDocument.CreateAny.</exception>
/// <exception cref="EDfmWriteError">The RTL refuses the text.</exception>
function DfmBinaryFileOf(const pOriginal, pText: TBytes; const pFileName: string): TBytes;

/// <summary>A DFM string literal as the IDE writes it (quotes, #nnn, continuation lines).</summary>
/// <param name="pValue">The string.</param>
/// <returns>7-bit ASCII, everything the RTL writes after the `=`; continuation lines are separated by CRLF and indented
/// relative to the property's object.</returns>
/// <exception cref="EDfmWriteError"><!-- drag-lint:auto exc -->via DRagLint.FieldRepo.DfmWrite.DfmTextToBinary: Delphi cannot read the DFM text:</exception>
/// <exception cref="ERangeError"><!-- drag-lint:auto exc -->via System.SysUtils.TStringBuilder.Create</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanGridColumn (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanText (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanWiring.PlanColumnName (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddCxRow (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddGridRow (DRagLint.FieldRepo.GridWrite.pas) (+6 more)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.BinaryToText, DRagLint.FieldRepo.DfmWrite.DfmTextToBinary, System.SysUtils.TEncoding.GetASCII, System.SysUtils.TEncoding.GetBytes/1, System.SysUtils.TrimRight, System.SysUtils.TStringBuilder.Append/1, System.SysUtils.TStringBuilder.Create/1, System.SysUtils.TStringBuilder.ToString/0, System.SysUtils.TStringHelper.IndexOf/1, System.SysUtils.TStringHelper.LastIndexOf/1, System.SysUtils.TStringHelper.Substring/1, System.SysUtils.TStringHelper.Substring/2</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.BinaryToText"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmTextToBinary"/>
/// <seealso cref="System.SysUtils.TEncoding.GetASCII"/>
/// <seealso cref="System.SysUtils.TEncoding.GetBytes"/>
/// <seealso cref="System.SysUtils.TrimRight"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmStringLiteral(const pValue: string): string;

/// <summary>What a DFM value stands for: the string of a string literal, else the value without blanks around it.</summary>
/// <param name="pLiteral">A value as SetProp takes it.</param>
/// <returns>The text TryProp gives for it.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.CheckDfm (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridRead.ItemProp (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridRead.ReadBands (DRagLint.FieldRepo.GridRead.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.ReadGridColumns (DRagLint.FieldRepo.GridWrite.pas), DRagLint.FieldRepo.GridWriteProps.SameDfmValue (DRagLint.FieldRepo.GridWriteProps.pas) (+1 more)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.DecodeLiteral, DRagLint.FieldRepo.DfmWrite.IsStringLiteral, System.SysUtils.Trim</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DecodeLiteral"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.IsStringLiteral"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmLiteralText(const pLiteral: string): string;

/// <summary>Editor properties text in the one form it is compared and stored in (TFrGridColumn.Properties).</summary>
/// <param name="pProperties">`Properties.*` lines, CRLF or LF between them.</param>
/// <returns>The lines with CRLF between them, no blanks at a line end, no empty line after the last one.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWrite.DfmEditorBlock (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWrite.TDfmDocument.TryEditor (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanGridColumn (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanGridEditor (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddCxRow (DRagLint.FieldRepo.GridWrite.pas) (+1 more)</para>
/// <para>Calls: Char, System.SysUtils.TrimRight, System.SysUtils.TStringHelper.Join/2, System.SysUtils.TStringHelper.Replace/2, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: string.Join(CRLF, VLines)</para>
/// <seealso cref="System.SysUtils.TrimRight"/>
/// <seealso cref="System.SysUtils.TStringHelper.Join"/>
/// <seealso cref="System.SysUtils.TStringHelper.Replace"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmEditorText(const pProperties: string): string;

/// <summary>The lines an in-place editor takes in the block of its item.</summary>
/// <param name="pClassName">Editor properties class; '' with no pProperties = no line.</param>
/// <param name="pProperties">`Properties.*` lines as TDfmDocument.TryEditor gives them.</param>
/// <returns>`PropertiesClassName = 'CLASS'`, then the lines of DfmEditorText(pProperties); not indented.</returns>
/// <exception cref="EDfmWriteError">pClassName is not an identifier; lines without a class; a line that is neither a
/// `Properties.NAME =` line nor an indented line of the value before it.</exception>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmDocument.SetEditor (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.PlanGridColumn (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.GridWrite.TGridWritePlanner.AddCxRow (DRagLint.FieldRepo.GridWrite.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.DfmEditorText, System.SysUtils.Exception.Create/1, System.SysUtils.IsValidIdent, System.SysUtils.Trim, System.SysUtils.TStringHelper.Split/1</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.DfmEditorText"/>
/// <seealso cref="System.SysUtils.Exception.Create"/>
/// <seealso cref="System.SysUtils.IsValidIdent"/>
/// <seealso cref="System.SysUtils.Trim"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmEditorBlock(const pClassName, pProperties: string): TArray<string>;

/// <summary>The text block of a component as the RTL writes it.</summary>
/// <param name="pBinary">A component stream (TStream.WriteComponent).</param>
/// <returns>Lines without line breaks, from the `object` line to its `end`.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWritePlan.StreamBlock (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.BinaryToText, System.SysUtils.TrimRight, System.SysUtils.TStringHelper.Split/1</para>
/// <para>Returns: TrimRight(BinaryToText(pBinary)).Split([CRLF])</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.BinaryToText"/>
/// <seealso cref="System.SysUtils.TrimRight"/>
/// <seealso cref="System.SysUtils.TStringHelper.Split"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DfmBlockOfStream(const pBinary: TBytes): TArray<string>;

/// <summary>Writes all files or none, with a backup of every file beside it.</summary>
/// <param name="pOutputs">New contents.</param>
/// <returns>The backup of each file. Backup name: `FILE.before-write-dfm-yyyymmdd-hhnnss`, never an existing file.</returns>
/// <exception cref="EDfmWriteError">A file does not have its OldBytes any more, or cannot be written; the files written
/// before it have their old bytes again and the message names the backups.</exception>
/// <remarks>
/// Every file is checked before the first byte is written, and replaced by a complete new one.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoCalcGen.WriteUnit (DRagLint.CLI.RepoCalcGen.pas), DRagLint.CLI.RepoEventGen.RunOptions (DRagLint.CLI.RepoEventGen.pas), DRagLint.CLI.RepoGridCopy.RunOptions (DRagLint.CLI.RepoGridCopy.pas), DRagLint.CLI.RepoGridWrite.RunOptions (DRagLint.CLI.RepoGridWrite.pas), DRagLint.FieldRepo.DfmWritePlan.ApplyDfmWrite (DRagLint.FieldRepo.DfmWritePlan.pas) (+5 more)</para>
/// <para>Calls: DRagLint.FieldRepo.DfmWrite.BackupName, DRagLint.FieldRepo.DfmWrite.CheckWritable, DRagLint.FieldRepo.DfmWrite.WriteAll</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.BackupName"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.CheckWritable"/>
/// <seealso cref="DRagLint.FieldRepo.DfmWrite.WriteAll"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function WriteOutputs(const pOutputs: TArray<TDfmwOutput>): TArray<string>;

/// <summary>Writes all files or none and leaves no backup beside them: for a caller that keeps the old bytes itself.</summary>
/// <param name="pOutputs">New contents.</param>
/// <param name="pKeptIn">Where the caller keeps the old bytes, for the message of a failure.</param>
/// <exception cref="EDfmWriteError">As WriteOutputs.</exception>
procedure ReplaceOutputs(const pOutputs: TArray<TDfmwOutput>; const pKeptIn: TArray<string>);

/// <summary>Index of a declaration.</summary>
/// <param name="pDecls">Declarations.</param>
/// <param name="pName">Field name (case-insensitive).</param>
/// <returns>The index, -1 = none.</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.FieldRepo.DfmWrite.TDfmUnitDocument.RemoveField (DRagLint.FieldRepo.DfmWrite.pas), DRagLint.FieldRepo.DfmWritePlan.CheckUnit (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.DeleteBlockReason (DRagLint.FieldRepo.DfmWritePlan.pas), DRagLint.FieldRepo.DfmWritePlan.TDfmWritePlanner.ItemDeleteReason (DRagLint.FieldRepo.DfmWritePlan.pas)</para>
/// <para>Calls: System.SysUtils.SameText/2</para>
/// <para>Returns: -1; VI</para>
/// <seealso cref="System.SysUtils.SameText"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function IndexOfDecl(const pDecls: TArray<TDfmwDecl>; const pName: string): Integer;

implementation

uses
  DRagLint.Core.Encoding,
  DRagLint.Core.FormText,
  DRagLint.Core.SourcePages,
  Winapi.Windows,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  System.Math,
  System.StrUtils;

const
  TAB = 9;
  LF = 10;
  CR = 13;
  QUOTE = 39; // apostrophe
  { what a token of the code is part of, see TokenContext }
  STRING_PLAIN = 0;
  STRING_FIELD = 1;
  STRING_SQL = 2;
  OFFSET_SQL_CALL = 3;     // SQL.Add('text'): the string is inside the parenthesis, counted from it
  OFFSET_TYPED_CONST = 4;  // Name: string = 'text'
  OFFSET_CONST = 2;        // Name = 'text'
  OFFSET_ASSIGN_PROP = 1;  // Prop := ..., counted back from the colon
  OFFSET_ASSIGN_SQL = 3;   // SQL.Text := ..., counted back from the colon
  REFERENCE_CALLS: array[0..3] of string = ('FieldByName', 'FindField', 'Locate', 'Lookup');
  { where the walk back from a token ends: the statement or declaration it is part of starts after one of these }
  STATEMENT_STOPS: array[0..15] of string = (';', 'begin', 'then', 'else', 'do', 'try', 'repeat', 'finally', 'except', 'end',
    'const', 'var', 'type', 'implementation', 'interface', 'resourcestring');
  { words that can stand before `[` without making it an index: a set constructor, an attribute }
  NO_INDEX_WORDS: array[0..27] of string = ('in', 'of', 'array', 'then', 'else', 'do', 'to', 'downto', 'and', 'or', 'not', 'xor',
    'div', 'mod', 'shl', 'shr', 'is', 'as', 'if', 'while', 'until', 'case', 'public', 'private', 'protected', 'published',
    'strict', 'class');
  { what opens a block that its own `end` closes }
  BLOCK_STARTS: array[0..3] of string = ('begin', 'try', 'case', 'asm');
  TYPE_BLOCK_STARTS: array[0..4] of string = ('record', 'class', 'object', 'interface', 'dispinterface');
  WORD_RECORD = 'record';
  WORD_BEGIN = 'begin';
  REFERENCE_PROPS: array[0..9] of string = ('Filter', 'IndexFieldNames', 'MasterFields', 'KeyFields', 'LookupKeyFields',
    'LookupResultField', 'ListField', 'DataField', 'FieldName', 'Sort');
  FIRST_NON_ASCII = $80;
  LAST_BLANK = 32;
  BYTE_MASK = $FF;
  LAST_ASCII = #$7E;
  UTF16_BOM_LENGTH = 2;
  UTF16_FIRST = $FE; // FE FF and FF FE are the two UTF-16 marks
  NAIVE_CHUNK = 48; // characters per line of the literal handed to the RTL (TParser has a line limit)
  MULTI_LINE_QUOTES = 3;
  STEP = '  '; // one nesting level of a DFM
  CRLF = #13#10;
  PROP_EDITOR_CLASS = 'PropertiesClassName';
  EDITOR_PREFIX = 'Properties.';
  EDITOR_LINE = '^Properties\.[A-Za-z_][A-Za-z0-9_.]*\s*=';
  BINDING_PREFIX = 'DataBinding.';
  { what the IDE writes before the editor of a grid column }
  BEFORE_EDITOR: array[0..2] of string = ('Tag', 'Caption', 'AlternateCaption');
  WORD_END = 'end';
  WORD_IMPLEMENTATION = 'implementation';
  RESOURCE_BYTE = $FF;
  UTF8_BOM: array[0..2] of Byte = ($EF, $BB, $BF);
  BINARY_SIGNATURE: array[0..3] of Byte = (Ord('T'), Ord('P'), Ord('F'), Ord('0'));
  BLOCK_KINDS: array[0..2] of string = ('object', 'inherited', 'inline');
  KIND_INHERITED = 'inherited';
  KIND_INLINE = 'inline';
  RES_NAME_AT = 3;        // FF + the type word, then the resource name
  RES_ORDINAL_LENGTH = 3; // a name given as FF + an ordinal word
  PROBE_PROP = 'P =';
  PROBE_HEAD = 'object A: TB' + CRLF + '  ' + PROBE_PROP + ' ';
  PROBE_TAIL = CRLF + WORD_END + CRLF;
  REFERENCE_BREAKS: array[0..11] of Char = (' ', '.', '=', '(', ')', '[', ']', '<', '>', ',', #13, #10);
  BACKUP_STAMP = '.before-write-dfm-';
  NEW_FILE_STAMP = '.write-dfm-new';
  OLD_FILE_STAMP = '.write-dfm-old'; // the file being replaced, for the moment of the replacement
  DIRECTIVE_MARK = '$';
  CHARACTER_MARK = '#';
  HARD_SPACE = #$00A0;
  BYTE_ORDER_MARK = #$FEFF;
  PAREN_COMMENT_LENGTH = 2; // (* and //
  CONDITIONAL_OPENS: array[0..3] of string = ('IF', 'IFDEF', 'IFNDEF', 'IFOPT');
  CONDITIONAL_BRANCHES: array[0..1] of string = ('ELSE', 'ELSEIF');
  CONDITIONAL_CLOSES: array[0..1] of string = ('ENDIF', 'IFEND');
  MEMBER_STOPS: array[0..17] of string = ('private', 'protected', 'public', 'strict', WORD_END, 'procedure', 'function',
    'constructor', 'destructor', 'property', 'class', 'const', 'type', 'var', '[', 'automated', 'operator', 'threadvar');

{ ---- RTL helpers ---- }

function DfmTextToBinary(const pText: TBytes): TBytes;
var
  VIn, VOut: TBytesStream;
begin
  VIn := TBytesStream.Create(pText);
  VOut := TBytesStream.Create;
  try
    try
      ObjectTextToBinary(VIn, VOut);
    except
      on E: Exception do
        Exception.RaiseOuterException(EDfmWriteError.Create('Delphi cannot read the DFM text: ' + E.Message));
    end;
    Result := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
end;

function BinaryToText(const pBinary: TBytes): string;
var
  VIn, VOut: TBytesStream;
begin
  VIn := TBytesStream.Create(pBinary);
  VOut := TBytesStream.Create;
  try
    ObjectBinaryToText(VIn, VOut);
    Result := TEncoding.UTF8.GetString(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
end;

function DfmBlockOfStream(const pBinary: TBytes): TArray<string>;
begin
  Result := TrimRight(BinaryToText(pBinary)).Split([CRLF]);
end;

function DfmStringLiteral(const pValue: string): string;
var
  VI: Integer;
  VText: TStringBuilder;
begin
  VText := TStringBuilder.Create(PROBE_HEAD);
  try
    if pValue = '' then
      VText.Append('''''');
    for VI := 1 to Length(pValue) do
    begin
      if (VI > 1) and (VI mod NAIVE_CHUNK = 1) then
        VText.Append(' +').Append(CRLF);
      VText.Append('#').Append(Ord(pValue[VI]));
    end;
    VText.Append(PROBE_TAIL);
    Result := BinaryToText(DfmTextToBinary(TEncoding.ASCII.GetBytes(VText.ToString)));
  finally
    VText.Free;
  end;
  Result := Result.Substring(Result.IndexOf(PROBE_PROP) + Length(PROBE_PROP));
  Result := TrimRight(Result.Substring(0, Result.LastIndexOf(WORD_END)));
end;

function IndexOfDecl(const pDecls: TArray<TDfmwDecl>; const pName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(pDecls) do
    if SameText(pDecls[VI].Name, pName) then
      Exit(VI);
end;

function StartsWithBytes(const pBytes: TBytes; const pStart: array of Byte): Boolean;
var
  VI: Integer;
begin
  Result := Length(pBytes) >= Length(pStart);
  if Result then
    for VI := 0 to High(pStart) do  // dl:ok index-possibly-out-of-range@b945 -- REVIEWED 2026-11-23 TT-DFMWRITE: Result is True only when pBytes is at least as long as pStart
      Result := Result and (pBytes[VI] = pStart[VI]);
end;

{ TDfmwBuffer }

constructor TDfmwBuffer.Create(const pBytes: TBytes; const pFileName: string);
begin
  inherited Create;
  FBytes := pBytes;
  FFileName := pFileName;
  if (Length(pBytes) >= UTF16_BOM_LENGTH) and (pBytes[0] >= UTF16_FIRST) and (pBytes[1] >= UTF16_FIRST) then
    Fail('UTF-16 text is not edited');
end;

procedure TDfmwBuffer.Fail(const pMessage: string);
begin
  raise EDfmWriteError.Create(FFileName + ': ' + pMessage);
end;

procedure TDfmwBuffer.ClearEdits;
begin
  FEdits := nil;
end;

procedure TDfmwBuffer.Edit(pPos, pLen: Integer; const pText: string; pByteText: Boolean);
var
  VEdit: TDfmwEdit;
  VC: Char;
begin
  for VC in pText do
    if VC > (if pByteText then Char(BYTE_MASK) else LAST_ASCII) then
      Fail('the new text is not ASCII: ' + Trim(pText));
  VEdit.Pos := pPos;
  VEdit.Len := pLen;
  VEdit.Text := if pByteText then pText else InNotation(pText);
  FEdits := FEdits + [VEdit];
end;

function TDfmwBuffer.InNotation(const pText: string): string;
begin
  Result := pText;
end;

{ By position; an insertion before a replacement at the same place, insertions in the order they were recorded. }
function TDfmwBuffer.SortedEdits: TArray<TDfmwEdit>;
var
  VI, VJ: Integer;
  VEdit: TDfmwEdit;
begin
  Result := Copy(FEdits);
  for VI := 1 to High(Result) do
  begin
    VEdit := Result[VI];
    VJ := VI - 1;
    while (VJ >= 0) and ((Result[VJ].Pos > VEdit.Pos)
      or ((Result[VJ].Pos = VEdit.Pos) and (Result[VJ].Len > 0) and (VEdit.Len = 0))) do
    begin
      Result[VJ + 1] := Result[VJ];
      Dec(VJ);
    end;
    Result[VJ + 1] := VEdit;
  end;
end;

{ The bytes of a text that holds one byte per character (a DFM read byte by byte): the low byte of each character; a
  character above 255 cannot be such a byte and becomes '?'. ASCII encoding turned every byte above 127 into '?'. }
function OneBytePerChar(const pText: string): TBytes;
var
  VI: Integer;
begin
  SetLength(Result, Length(pText));
  for VI := 1 to Length(pText) do
    Result[VI - 1] := if Ord(pText[VI]) > BYTE_MASK then Ord('?') else Ord(pText[VI]);
end;

function TDfmwBuffer.Output: TBytes;
var
  VEdit: TDfmwEdit;
  VDone: Integer;
  VOut: TBytesStream;
  VText: TBytes;
begin
  if Length(FEdits) = 0 then
    Exit(FBytes);
  VDone := 0;
  VOut := TBytesStream.Create;
  try
    for VEdit in SortedEdits do
    begin
      if VEdit.Pos < VDone then
        Fail('two changes edit the same text');
      VOut.WriteBuffer(FBytes, VDone, VEdit.Pos - VDone);
      VText := OneBytePerChar(VEdit.Text);
      VOut.WriteBuffer(VText, Length(VText));
      VDone := VEdit.Pos + VEdit.Len;
    end;
    VOut.WriteBuffer(FBytes, VDone, Length(FBytes) - VDone);
    Result := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
  end;
end;

function TDfmwBuffer.BomLength: Integer;
begin
  Result := if StartsWithBytes(FBytes, UTF8_BOM) then Length(UTF8_BOM) else 0;
end;

function TDfmwBuffer.LineStart(pPos: Integer): Integer;
var
  VFirst: Integer;
begin
  Result := pPos;
  VFirst := BomLength;
  while (Result > VFirst) and (FBytes[Result - 1] not in [LF, CR]) do
    Dec(Result);
end;

{ The byte after the line end of the line pPos is on. }
function TDfmwBuffer.LineEnd(pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result < Length(FBytes)) and (FBytes[Result] not in [LF, CR]) do
    Inc(Result);
  if (Result < Length(FBytes)) and (FBytes[Result] = CR) then
    Inc(Result);
  if (Result < Length(FBytes)) and (FBytes[Result] = LF) then
    Inc(Result);
end;

function TDfmwBuffer.IsBlank(pFrom, pTo: Integer): Boolean;
var
  VI: Integer;
begin
  Result := True;
  for VI := pFrom to pTo - 1 do
    if FBytes[VI] > LAST_BLANK then
      Exit(False);
end;

{ Raises unless the text pFrom..pTo has its lines to itself and the last of them has a line end. }
procedure TDfmwBuffer.CheckWholeLine(pFrom, pTo: Integer; const pWhat: string);
begin
  if not (IsBlank(LineStart(pFrom), pFrom) and IsBlank(pTo, LineEnd(pTo))) then
    Fail(pWhat + ' shares its line with other text');
  if EolAt(pTo) = '' then
    Fail(pWhat + ' is on a line without a line end');
end;

{ The line end of the line pPos is on; '' at the end of the file. }
function TDfmwBuffer.EolAt(pPos: Integer): string;
var
  VI: Integer;
begin
  Result := '';
  for VI := LineEnd(pPos) - 1 downto pPos do
    if FBytes[VI] in [LF, CR] then
      Result := Char(FBytes[VI]) + Result
    else
      Break;
end;

function TDfmwBuffer.IndentAt(pPos: Integer): string;
var
  VI, VStart: Integer;
begin
  VStart := LineStart(pPos);
  Result := StringOfChar(' ', pPos - VStart);
  for VI := VStart to pPos - 1 do
    if FBytes[VI] = TAB then
      Result[VI - VStart + 1] := #9;
end;
{ Bytes as text, one character per byte: offsets stay valid, only ASCII parts mean something. }
function TDfmwBuffer.Slice(pFrom, pTo: Integer): string;
var
  VI: Integer;
begin
  SetLength(Result, pTo - pFrom);
  for VI := pFrom to pTo - 1 do
    Result[VI - pFrom + 1] := Char(FBytes[VI]);
end;

{ ---- DFM ---- }

function IsBinaryDfm(const pBytes: TBytes): Boolean;
begin
  Result := StartsWithBytes(pBytes, [RESOURCE_BYTE]) or StartsWithBytes(pBytes, BINARY_SIGNATURE);
end;

{ The bracket that closes one; #0 for any other character. }
function CloserOf(pOpener: Char): Char;
begin
  case pOpener of
    '(': Result := ')';
    '[': Result := ']';
    '<': Result := '>';
    '{': Result := '}';
  else
    Result := #0;
  end;
end;
function IsWordByte(pByte: Byte): Boolean;
begin
  Result := (pByte >= FIRST_NON_ASCII) or CharInSet(Char(pByte), ['A'..'Z', 'a'..'z', '0'..'9', '_']);
end;

{ TDfmDocument }

{ The number of a character has no meaning for the ANSI strings of an old form: it is written as the bytes of the page. }
function TDfmDocument.InNotation(const pText: string): string;
begin
  if not FHasByteCodes then
    Exit(pText);
  var VMissing: Integer;
  Result := CharactersToCodes(pText, FPage, VMissing);
  if VMissing <> 0 then
    Refuse('code-page', Format('the form is in code page %d, which does not have the character U+%.4x or has another letter under that number, ' +
      'and Delphi 2007 and older can hold no other letters', [FPage.CodePage, VMissing]));
end;

function TDfmDocument.NewText(const pText: string): string;
begin
  Result := InNotation(pText);
end;

constructor TDfmDocument.Create(const pBytes: TBytes; const pFileName: string; const pPath: string);
begin
  if IsBinaryDfm(pBytes) then
    raise EDfmWriteError.Create(pFileName + ': a binary DFM is not written (make it text first: convert -i -t <file>)');
  inherited Create(pBytes, pFileName);
  FUtf8 := BomLength > 0; // as TParser: without a BOM the text is ANSI
  var VPath: string := if pPath = '' then pFileName else pPath;
  var VDeclared: TDeclaredPage := TSourcePages.DeclaredFor(VPath);
  var VPage: TSourcePage := TSourcePage.OfFile(VPath, pBytes, spfEdit);
  if (VDeclared.Page <> 0) and (VPage.Origin.IsDeclared or (VPage.Origin = spoAscii)) and (VPage.TextPage <> Integer(TEncoding.UTF8.CodePage)) then
  begin
    FPage := VPage.Encoding;
    FHasByteCodes := VDeclared.OldForms;
  end;
  try
    DfmTextToBinary(pBytes);
  except
    on E: EDfmWriteError do
      Fail(E.Message);
  end;
  Parse;
end;

procedure TDfmDocument.SkipBlanks;
begin
  while (FPos < Length(Bytes)) and (Bytes[FPos] <= LAST_BLANK) do
    Inc(FPos);
end;

function TDfmDocument.At(pChar: Char): Boolean;
begin
  Result := (FPos < Length(Bytes)) and (Bytes[FPos] = Ord(pChar));
end;

{ A dotted identifier or a number; '' when the next byte starts none. }
function TDfmDocument.ReadWord: string;
var
  VStart: Integer;
begin
  VStart := FPos;
  while (FPos < Length(Bytes)) and (IsWordByte(Bytes[FPos]) or At('.')) do
    Inc(FPos);
  Result := Slice(VStart, FPos);
end;

{ A string value: quoted runs, #nnn and ` + ` continuations. }
procedure TDfmDocument.SkipQuoted;
var
  VAfter: Integer;
begin
  while FPos < Length(Bytes) do
    if At('''') then
    begin
      repeat
        Inc(FPos);
        if (FPos >= Length(Bytes)) or (Bytes[FPos] in [LF, CR]) then
          Fail('unterminated string');
      until At('''');
      Inc(FPos);
    end
    else if At('#') then
    begin
      Inc(FPos);
      ReadWord;
    end
    else
    begin
      VAfter := FPos;
      SkipBlanks;
      if not At('+') then
      begin
        FPos := VAfter;
        Exit;
      end;
      Inc(FPos);
      SkipBlanks;
    end;
end;

{ From after the opening bracket to the byte after the closing one. }
procedure TDfmDocument.SkipList(pClose: Char);
var
  VC: Char;
begin
  while FPos < Length(Bytes) do
  begin
    if At('''') or At('#') then
    begin
      SkipQuoted;
      Continue;
    end;
    VC := Char(Bytes[FPos]);
    Inc(FPos);
    if VC = pClose then
      Exit;
    if (pClose <> '}') and (CloserOf(VC) <> #0) then
      SkipList(CloserOf(VC));
  end;
  Fail('unterminated value');
end;

procedure TDfmDocument.SkipValue;
var
  VC: Char;
begin
  if FPos >= Length(Bytes) then
    Fail('a property without a value');
  VC := Char(Bytes[FPos]);
  if At('''') or At('#') then
    SkipQuoted
  else if CloserOf(VC) <> #0 then
  begin
    Inc(FPos);
    SkipList(CloserOf(VC));
  end
  else
    while (FPos < Length(Bytes)) and (Bytes[FPos] > LAST_BLANK) do
      Inc(FPos);
end;

procedure TDfmDocument.ReadHeader(const pKind: string; pStart, pParent: Integer);
var
  VObject: TDfmwObject;
begin
  VObject := Default(TDfmwObject);
  VObject.Kind := LowerCase(pKind);
  VObject.Parent := pParent;
  VObject.Start := pStart;
  VObject.ObjClass := ReadWord;
  VObject.HeaderEnd := FPos;
  SkipBlanks;
  if At(':') then
  begin
    Inc(FPos);
    SkipBlanks;
    VObject.Name := VObject.ObjClass;
    VObject.ObjClass := ReadWord;
    VObject.HeaderEnd := FPos;
    SkipBlanks;
  end;
  if At('[') then
  begin
    Inc(FPos);
    SkipList(']');
    VObject.HeaderEnd := FPos;
  end;
  FObjects := FObjects + [VObject];
end;

procedure TDfmDocument.ReadProp(const pName: string; pStart, pOwner: Integer);
var
  VProp: TDfmwProp;
begin
  if (pName = '') or (pOwner < 0) or (not At('=')) then
    Fail('unexpected text at byte ' + IntToStr(pStart));
  Inc(FPos);
  VProp.Name := pName;
  VProp.Start := pStart;
  VProp.EqualEnd := FPos;
  SkipBlanks;
  VProp.ValueStart := FPos;
  SkipValue;
  VProp.ValueEnd := FPos;
  FObjects[pOwner].Props := FObjects[pOwner].Props + [VProp];  // dl:ok index-possibly-out-of-range@9422 -- REVIEWED 2026-11-23 TT-DFMWRITE: Fail raises for pOwner below 0; the caller passes an index into FObjects
end;

procedure TDfmDocument.Parse;
var
  VWord: string;
  VStart, VOwner: Integer;
begin
  FPos := BomLength;
  VOwner := -1;
  SkipBlanks;
  while FPos < Length(Bytes) do
  begin
    VStart := FPos;
    VWord := ReadWord;
    SkipBlanks;
    if At('=') or ((VOwner < 0) and (Length(FObjects) > 0)) then
      ReadProp(VWord, VStart, VOwner)
    else if MatchText(VWord, BLOCK_KINDS) then
    begin
      ReadHeader(VWord, VStart, VOwner);
      VOwner := High(FObjects);  // dl:ok index-possibly-out-of-range@9a95 -- REVIEWED 2026-11-23 TT-DFMWRITE: VOwner is -1 or an index into FObjects, tested in the same condition
    end
    else if SameText(VWord, WORD_END) and (VOwner >= 0) then
    begin
      FObjects[VOwner].EndStart := VStart;
      FObjects[VOwner].Finish := VStart + Length(WORD_END);
      VOwner := FObjects[VOwner].Parent;
    end
    else
      ReadProp(VWord, VStart, VOwner);
    SkipBlanks;
  end;
  if (VOwner >= 0) or (Length(FObjects) = 0) then
    Fail('not a complete DFM');
end;

function TDfmDocument.FindObject(const pName, pParentName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(FObjects) do
    if SameText(FObjects[VI].Name, pName) and ((pParentName = '')
      or ((FObjects[VI].Parent >= 0) and SameText(FObjects[FObjects[VI].Parent].Name, pParentName))) then
    begin
      if Result >= 0 then
        Fail('more than one component ' + pName);
      Result := VI;
    end;
end;

function IndexOfProp(const pObject: TDfmwObject; const pName: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 0 to High(pObject.Props) do
    if SameText(pObject.Props[VI].Name, pName) then
      Exit(VI);
end;

{ Text of a quoted run; pRaw has one character per byte. }
function DecodeRun(const pRaw: string; pUtf8: Boolean; pPage: TEncoding): string;
var
  VI: Integer;
  VBytes: TBytes;
begin
  SetLength(VBytes, Length(pRaw));
  for VI := 1 to Length(pRaw) do
    VBytes[VI - 1] := Byte(Ord(pRaw[VI]) and BYTE_MASK);
  Result := if pUtf8 then TEncoding.UTF8.GetString(VBytes) else if pPage <> nil then pPage.GetString(VBytes) else TSourcePage.ByteText(VBytes);
end;

{ The string a literal stands for; pSource has one character per byte. pPage = the declared page, nil without one. }
function DecodeLiteral(const pSource: string; pUtf8: Boolean; pPage: TEncoding = nil): string;
var
  VI, VStart: Integer;
  VText: TStringBuilder;
begin
  VText := TStringBuilder.Create;
  try
    VI := 1;
    while VI <= Length(pSource) do
    begin
      VStart := VI;
      Inc(VI);
      if pSource[VStart] = '#' then
      begin
        while (VI <= Length(pSource)) and CharInSet(pSource[VI], ['0'..'9', '$', 'A'..'F', 'a'..'f']) do
          Inc(VI);
        VText.Append(Char(StrToInt(Copy(pSource, VStart + 1, VI - VStart - 1))));
      end
      else if pSource[VStart] = '''' then
      begin
        VI := Pos('''', pSource, VI);
        VText.Append(DecodeRun(Copy(pSource, VStart + 1, VI - VStart - 1), pUtf8, pPage));
        Inc(VI);
        if (VI <= Length(pSource)) and (pSource[VI] = '''') then
          VText.Append(''''); // a doubled quote: the next run starts with it
      end;
    end;
    Result := VText.ToString;
  finally
    VText.Free;
  end;
end;

function IsStringLiteral(const pText: string): Boolean;
begin
  Result := (pText <> '') and CharInSet(pText[1], ['''', '#']);
end;

function DfmLiteralText(const pLiteral: string): string;
begin
  Result := Trim(pLiteral);
  if IsStringLiteral(Result) then
    Result := DecodeLiteral(Result, False);
end;

{ The string a literal of this form stands for. }
function TDfmDocument.TextOfLiteral(const pSource: string): string;
begin
  var VSource: string := pSource;
  if FHasByteCodes then
  begin
    var VBytes: TBytes := CodesToCharacters(OneBytePerChar(pSource), FPage);
    VSource := StringOfChar(#0, Length(VBytes));
    for var VAt: Integer := 0 to High(VBytes) do
      VSource[VAt + 1] := Char(VBytes[VAt]);
  end;
  Result := DecodeLiteral(VSource, FUtf8, FPage);
end;

function TDfmDocument.TryProp(pObject: Integer; const pName: string; out pText: string): Boolean;
var
  VIdx: Integer;
begin
  pText := '';
  VIdx := IndexOfProp(FObjects[pObject], pName);  // dl:ok index-possibly-out-of-range@ee4a -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  Result := VIdx >= 0;
  if not Result then
    Exit;
  pText := Slice(FObjects[pObject].Props[VIdx].ValueStart, FObjects[pObject].Props[VIdx].ValueEnd);
  if IsStringLiteral(pText) then
    pText := TextOfLiteral(pText);
end;

function StreamRank(const pName: string; const pOrder: TArray<string>): Integer;
begin
  Result := IndexText(pName, pOrder);
  if Result < 0 then
    Result := MaxInt;
end;

{ Start of the line before which a new property goes. }
function TDfmDocument.InsertPosition(pObject: Integer; const pName: string; const pOrder: TArray<string>): Integer;
var
  VProp: TDfmwProp;
  VAfterStart, VAfterEnd, VRank: Integer;
begin
  VAfterStart := FObjects[pObject].Start;
  VAfterEnd := FObjects[pObject].HeaderEnd;
  VRank := StreamRank(pName, pOrder);
  for VProp in FObjects[pObject].Props do
    if StreamRank(VProp.Name, pOrder) <= VRank then
    begin
      VAfterStart := VProp.Start;
      VAfterEnd := VProp.ValueEnd;
    end;
  CheckWholeLine(VAfterStart, VAfterEnd, 'the text before ' + pName);
  Result := LineEnd(VAfterEnd);
end;

procedure TDfmDocument.SetProp(pObject: Integer; const pName, pLiteral: string; const pOrder: TArray<string>; pByteText: Boolean);
var
  VIdx: Integer;
  VProp: TDfmwProp;
  VEol, VText, VIndent: string;
begin
  VEol := EolAt(FObjects[pObject].HeaderEnd);  // dl:ok index-possibly-out-of-range@66a5 -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  VIndent := IndentAt(FObjects[pObject].Start);
  VText := pLiteral.Replace(CRLF, VEol + VIndent);
  if not (VText.StartsWith(' ') or VText.StartsWith(VEol)) then
    VText := ' ' + VText;
  VIdx := IndexOfProp(FObjects[pObject], pName);
  if VIdx < 0 then
    Edit(InsertPosition(pObject, pName, pOrder), 0, VIndent + STEP + pName + ' =' + VText + VEol, pByteText)
  else
  begin
    VProp := FObjects[pObject].Props[VIdx];
    Edit(VProp.EqualEnd, VProp.ValueEnd - VProp.EqualEnd, VText, pByteText);
  end;
end;

procedure TDfmDocument.RemoveProp(pObject: Integer; const pName: string);
var
  VIdx, VStart: Integer;
  VProp: TDfmwProp;
begin
  VIdx := IndexOfProp(FObjects[pObject], pName);  // dl:ok index-possibly-out-of-range@ee4a -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  if VIdx < 0 then
    Exit;
  VProp := FObjects[pObject].Props[VIdx];
  CheckWholeLine(VProp.Start, VProp.ValueEnd, pName);
  VStart := LineStart(VProp.Start);
  Edit(VStart, LineEnd(VProp.ValueEnd) - VStart, '');
end;

function DfmEditorText(const pProperties: string): string;
var
  VLine: string;
  VLines: TArray<string>;
begin
  VLines := nil;
  for VLine in pProperties.Replace(CRLF, Char(LF)).Split([Char(LF)]) do
    VLines := VLines + [TrimRight(VLine)];
  while (Length(VLines) > 0) and (VLines[High(VLines)] = '') do
    SetLength(VLines, High(VLines));
  Result := string.Join(CRLF, VLines);
end;

function IsEditorProp(const pName: string): Boolean;
begin
  Result := SameText(pName, PROP_EDITOR_CLASS) or StartsText(EDITOR_PREFIX, pName);
end;

function TDfmDocument.TryEditor(pObject: Integer; out pClassName, pProperties: string): Boolean;
var
  VProp: TDfmwProp;
  VIndent, VLine: string;
  VLines, VValue: TArray<string>;
  VI: Integer;
begin
  pClassName := '';
  pProperties := '';
  if (pObject < 0) or (pObject > High(FObjects)) then
    Exit(False);
  Result := TryProp(pObject, PROP_EDITOR_CLASS, pClassName);
  VLines := nil;
  for VProp in FObjects[pObject].Props do
    if StartsText(EDITOR_PREFIX, VProp.Name) then
    begin
      Result := True;
      VIndent := IndentAt(VProp.Start);
      VValue := DfmEditorText(Slice(VProp.Start, VProp.ValueEnd)).Split([CRLF]);
      for VI := 0 to High(VValue) do
      begin
        VLine := VValue[VI];
        if (VI > 0) and VLine.StartsWith(VIndent) then
          VLine := VLine.Substring(Length(VIndent));
        VLines := VLines + [VLine];
      end;
    end;
  pProperties := string.Join(CRLF, VLines);
end;

function DfmEditorBlock(const pClassName, pProperties: string): TArray<string>;
var
  VLine: string;
  VOpen: Boolean;
begin
  Result := nil;
  if (pClassName <> '') and not IsValidIdent(pClassName) then
    raise EDfmWriteError.Create('not an editor properties class name: ' + pClassName);
  if pClassName <> '' then
    Result := [PROP_EDITOR_CLASS + ' = ''' + pClassName + ''''];
  if DfmEditorText(pProperties) = '' then
    Exit;
  if pClassName = '' then
    raise EDfmWriteError.Create('editor properties without ' + PROP_EDITOR_CLASS);
  VOpen := False;
  for VLine in DfmEditorText(pProperties).Split([CRLF]) do
  begin
    if (VLine = '') or (if VLine[1] <= ' ' then not VOpen else not TRegEx.IsMatch(VLine, EDITOR_LINE, [roIgnoreCase])) then
      raise EDfmWriteError.Create('not a line of ' + EDITOR_PREFIX + '*: ' + Trim(VLine));
    VOpen := True;
    Result := Result + [VLine];
  end;
end;

procedure TDfmDocument.SetEditor(pObject: Integer; const pClassName, pProperties: string);
var
  VProp: TDfmwProp;
  VEol, VText, VIndent, VLine: string;
  VAt, VStart, VAfterStart, VAfterEnd: Integer;
begin
  if (pObject < 0) or (pObject > High(FObjects)) then
  begin
    Fail('no object ' + IntToStr(pObject));
    Exit; // Fail raises; the Exit states the bound for a reader
  end;
  VEol := EolAt(FObjects[pObject].HeaderEnd);
  if VEol = '' then
    Fail('no line end after the header of ' + FObjects[pObject].Name);
  VIndent := IndentAt(FObjects[pObject].Start) + STEP;
  VText := '';
  try
    for VLine in DfmEditorBlock(pClassName, pProperties) do
      VText := VText + VIndent + VLine + VEol;
  except
    on E: EDfmWriteError do
      Fail(E.Message);
  end;
  VAt := -1;
  VAfterStart := FObjects[pObject].Start;
  VAfterEnd := FObjects[pObject].HeaderEnd;
  for VProp in FObjects[pObject].Props do
    if IsEditorProp(VProp.Name) then
    begin
      CheckWholeLine(VProp.Start, VProp.ValueEnd, VProp.Name);
      VStart := LineStart(VProp.Start);
      if VAt < 0 then
        VAt := VStart;
      Edit(VStart, LineEnd(VProp.ValueEnd) - VStart, '');
    end
    else if (VAt < 0) and (MatchText(VProp.Name, BEFORE_EDITOR) or StartsText(BINDING_PREFIX, VProp.Name)) then
    begin
      VAfterStart := VProp.Start;
      VAfterEnd := VProp.ValueEnd;
    end;
  if VText = '' then
    Exit;
  if VAt < 0 then
  begin
    CheckWholeLine(VAfterStart, VAfterEnd, 'the text before ' + PROP_EDITOR_CLASS);
    VAt := LineEnd(VAfterEnd);
  end;
  Edit(VAt, 0, VText);
end;

{ Start of the line before which a new child goes. }
function TDfmDocument.ChildInsertPosition(pParent: Integer; const pSiblings: TArray<string>): Integer;
var
  VI, VLast, VNext: Integer;
begin
  VLast := -1;
  VNext := FObjects[pParent].EndStart;
  for VI := High(FObjects) downto pParent + 1 do
    if FObjects[VI].Parent = pParent then
    begin
      VNext := FObjects[VI].Start;
      if (VLast < 0) and MatchText(FObjects[VI].Name, pSiblings) then
        VLast := VI;
    end;
  if VLast >= 0 then
  begin
    CheckWholeLine(FObjects[VLast].EndStart, FObjects[VLast].Finish, 'the end of ' + FObjects[VLast].Name);
    Exit(LineEnd(FObjects[VLast].Finish));
  end;
  Result := LineStart(VNext);
  if not IsBlank(Result, VNext) then
    Fail('the text of ' + FObjects[pParent].Name + ' is not one item per line');
end;

procedure TDfmDocument.InsertChild(pParent: Integer; const pBlock, pSiblings: TArray<string>);
var
  VLine, VText, VIndent, VEol: string;
begin
  VText := '';
  VEol := EolAt(FObjects[pParent].HeaderEnd);  // dl:ok index-possibly-out-of-range@eec8 -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  if VEol = '' then
    Fail('no line end after the header of ' + FObjects[pParent].Name);
  VIndent := IndentAt(FObjects[pParent].Start) + STEP;
  for VLine in pBlock do
    VText := VText + VIndent + VLine + VEol;
  Edit(ChildInsertPosition(pParent, pSiblings), 0, VText);
end;

procedure TDfmDocument.SetObjectClass(pObject: Integer; const pClass: string);
var
  VHeader, VOld: string;
  VAt: Integer;
begin
  VOld := FObjects[pObject].ObjClass;
  VHeader := Slice(FObjects[pObject].Start, FObjects[pObject].HeaderEnd);
  VAt := VHeader.LastIndexOf(VOld);
  if (VOld = '') or (VAt < 0) then
    Fail(FObjects[pObject].Name + ' has no class in its header');
  { counted from the end: the name before the class may have more bytes than characters }
  Edit(FObjects[pObject].HeaderEnd - (Length(VHeader) - VAt), Length(VOld), pClass);
end;

procedure TDfmDocument.RemoveObject(pObject: Integer);
var
  VStart: Integer;
begin
  CheckWholeLine(FObjects[pObject].EndStart, FObjects[pObject].Finish, 'the end of ' + FObjects[pObject].Name);  // dl:ok index-possibly-out-of-range@68ce -- REVIEWED 2026-11-23 TT-DFMWRITE: an index into Objects from FindObject, documented; ApplyItem refuses -1
  VStart := LineStart(FObjects[pObject].Start);
  if not IsBlank(VStart, FObjects[pObject].Start) then
    Fail(FObjects[pObject].Name + ' shares its line with other text');
  Edit(VStart, LineEnd(FObjects[pObject].Finish) - VStart, '');
end;

{ ---- 2.2 D06: subtree move, binary DFM through text ---- }

constructor EDfmWriteRefusal.Create(const pFileName, pCode, pMessage: string);
begin
  inherited Create(pFileName + ': ' + pCode + ': ' + pMessage);
  FCode := pCode;
end;

function BytesEqual(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

function HasHighByte(const pText: string): Boolean;
var
  VC: Char;
begin
  Result := False;
  for VC in pText do
    if Ord(VC) >= FIRST_NON_ASCII then
      Exit(True);
end;

{ Offset of the TPF0 stream: 0 for a bare stream, else the end of the resource header (FF, type word, name, flags
  word, size dword) after checking that the size is the rest of the file. }
function BinaryStreamStart(const pBytes: TBytes; const pFileName: string): Integer;
var
  VSize: Cardinal;
begin
  if StartsWithBytes(pBytes, BINARY_SIGNATURE) then
    Exit(0);
  Result := RES_NAME_AT;
  if (Length(pBytes) > Result) and (pBytes[Result] = RESOURCE_BYTE) then
    Inc(Result, RES_ORDINAL_LENGTH)
  else
  begin
    while (Result < Length(pBytes)) and (pBytes[Result] <> 0) do
      Inc(Result);
    Inc(Result);
  end;
  Inc(Result, SizeOf(Word));
  if Result + SizeOf(VSize) > Length(pBytes) then
    raise EDfmWriteRefusal.Create(pFileName, 'binary-header', 'the resource header is cut short');
  Move(pBytes[Result], VSize, SizeOf(VSize));
  Inc(Result, SizeOf(VSize));
  if (Int64(VSize) <> Length(pBytes) - Result) or not StartsWithBytes(Copy(pBytes, Result, Length(BINARY_SIGNATURE)), BINARY_SIGNATURE) then
    raise EDfmWriteRefusal.Create(pFileName, 'binary-header', 'the resource header does not state the size of the stream after it');
end;

function TDfmwBuffer.Removed(pPos: Integer; pAtStart: Boolean): Boolean;
var
  VEdit: TDfmwEdit;
begin
  Result := False;
  for VEdit in FEdits do
    if (VEdit.Len > 0) and (pPos < VEdit.Pos + VEdit.Len) and ((pPos > VEdit.Pos) or (pAtStart and (pPos = VEdit.Pos))) then
      Exit(True);
end;

function TDfmDocument.LastInside(pObject: Integer): Integer;
begin
  Result := pObject;
  while (Result < High(FObjects)) and (FObjects[Result + 1].Start < FObjects[pObject].Finish) do
    Inc(Result);
end;

function TDfmDocument.InFrame(pObject, pTop: Integer): Boolean;
var
  VI: Integer;
begin
  Result := False;
  VI := FObjects[pObject].Parent;  // dl:ok index-possibly-out-of-range@5e78 -- REVIEWED 2026-12-21 D06: private helper; ExtractObject / InsertObjectText pass an index into Objects and the walk follows Parent links, which are -1 or indices into Objects
  while VI >= 0 do
  begin
    if FObjects[VI].Kind = KIND_INLINE then
      Exit(True);
    if VI = pTop then
      Exit;
    VI := FObjects[VI].Parent;
  end;
end;

procedure TDfmDocument.Refuse(const pCode, pMessage: string);
begin
  raise EDfmWriteRefusal.Create(FileName, pCode, pMessage);
end;

constructor TDfmDocument.CreateAny(const pBytes: TBytes; const pFileName: string; const pPath: string);
var
  VAt: Integer;
  VIn, VOut: TBytesStream;
  VText: TBytes;
begin
  if not IsBinaryDfm(pBytes) then
  begin
    Create(pBytes, pFileName, pPath);
    Exit;
  end;
  VAt := BinaryStreamStart(pBytes, pFileName);
  VIn := TBytesStream.Create(pBytes);
  VOut := TBytesStream.Create;
  try
    VIn.Position := VAt;
    try
      ObjectBinaryToText(VIn, VOut);
    except
      on E: Exception do
        Exception.RaiseOuterException(EDfmWriteError.Create(pFileName + ': Delphi cannot read the binary DFM: ' + E.Message));
    end;
    VText := Copy(VOut.Bytes, 0, VOut.Size);
  finally
    VOut.Free;
    VIn.Free;
  end;
  if not BytesEqual(DfmTextToBinary(VText), Copy(pBytes, VAt, Length(pBytes) - VAt)) then
    raise EDfmWriteRefusal.Create(pFileName, 'binary-roundtrip', 'the RTL text of the stream does not convert back to the same bytes');
  Create(VText, pFileName, pPath);
  FHasByteCodes := False; // the RTL wrote the numbers: they are those of characters
  FIsBinary := True;
  FBinaryHeader := Copy(pBytes, 0, VAt);
  FBinaryBytes := pBytes;
end;

function TDfmDocument.ExtractObject(pObject: Integer): TDfmwSubtree;
var
  VI, VStart: Integer;
begin
  if (pObject < 0) or (pObject > High(FObjects)) then
    Fail('no object ' + IntToStr(pObject));
  if pObject = 0 then
    Refuse('root-object', FObjects[0].Name + ' is the form itself');
  if FObjects[pObject].Kind = KIND_INHERITED then
    Refuse('inherited-object', FObjects[pObject].Name + ' is inherited: its object belongs to the ancestor form');
  RemoveObject(pObject);
  VStart := LineStart(FObjects[pObject].Start);
  Result := Default(TDfmwSubtree);
  Result.Kind := FObjects[pObject].Kind;
  Result.Name := FObjects[pObject].Name;
  Result.ObjClass := FObjects[pObject].ObjClass;
  Result.Indent := Slice(VStart, FObjects[pObject].Start);
  Result.Text := Slice(VStart, LineEnd(FObjects[pObject].Finish));
  Result.Utf8 := FUtf8;
  for VI := pObject to LastInside(pObject) do
    if (FObjects[VI].Name <> '') and ((VI = pObject) or not InFrame(VI, pObject)) then
      Result.Names := Result.Names + [FObjects[VI].Name];
end;

{ pText with pOld at the start of each line replaced by pNew; a blank line stays as it is. '' when a line that is not
  blank does not start with pOld. }
function Reindent(const pText, pOld, pNew: string; out pOk: Boolean): string;
var
  VBuilder: TStringBuilder;
  VAt, VEnd: Integer;
  VLine: string;
begin
  pOk := True;
  VBuilder := TStringBuilder.Create;
  try
    VAt := 1;
    while VAt <= Length(pText) do
    begin
      VEnd := VAt;
      while (VEnd <= Length(pText)) and not CharInSet(pText[VEnd], [#10, #13]) do
        Inc(VEnd);
      while (VEnd <= Length(pText)) and CharInSet(pText[VEnd], [#10, #13]) do
        Inc(VEnd);
      VLine := Copy(pText, VAt, VEnd - VAt);
      if VLine.StartsWith(pOld) then
        VBuilder.Append(pNew).Append(VLine.Substring(Length(pOld)))
      else if Trim(VLine) = '' then
        VBuilder.Append(VLine)
      else
      begin
        pOk := False;
        Exit('');
      end;
      VAt := VEnd;
    end;
    Result := VBuilder.ToString;
  finally
    VBuilder.Free;
  end;
end;

procedure TDfmDocument.InsertObjectText(pParent: Integer; const pSubtree: TDfmwSubtree; const pSiblings: TArray<string>);
var
  VI, VPos: Integer;
  VIndent, VText: string;
  VOk: Boolean;
begin
  if (pParent < 0) or (pParent > High(FObjects)) then
    Fail('no object ' + IntToStr(pParent));
  VPos := ChildInsertPosition(pParent, pSiblings);
  if Removed(FObjects[pParent].Start, True) or Removed(VPos, False) then
    Refuse('move-into-self', FObjects[pParent].Name + ' is inside a block this form gives away');
  for VI := 0 to High(FObjects) do
    if (FObjects[VI].Name <> '') and MatchText(FObjects[VI].Name, pSubtree.Names) and not InFrame(VI, -1)
      and not Removed(FObjects[VI].Start, True) then
      Refuse('name-taken', 'the form has a component ' + FObjects[VI].Name + ' already');
  if (pSubtree.Utf8 <> FUtf8) and HasHighByte(pSubtree.Text) then
    Refuse('encoding-mismatch', pSubtree.Name + ' holds bytes above 127 and the two DFMs differ in UTF-8 / ANSI');
  VIndent := IndentAt(FObjects[pParent].Start) + STEP;
  VText := pSubtree.Text;
  if VIndent <> pSubtree.Indent then
  begin
    VText := Reindent(pSubtree.Text, pSubtree.Indent, VIndent, VOk);
    if not VOk then
      Refuse('subtree-indent', 'a line of ' + pSubtree.Name + ' does not start with its indentation');
  end;
  Edit(VPos, 0, VText, True);
end;

{ A resource header with the size of pBody, then pBody. }
function WithHeader(const pHeader, pBody: TBytes): TBytes;
var
  VSize: Cardinal;
begin
  Result := Copy(pHeader);
  if Length(Result) > 0 then
  begin
    VSize := Length(pBody);
    Move(VSize, Result[Length(Result) - SizeOf(VSize)], SizeOf(VSize));
  end;
  Result := Result + pBody;
end;

function DfmBinaryFileOf(const pOriginal, pText: TBytes; const pFileName: string): TBytes;
begin
  Result := WithHeader(Copy(pOriginal, 0, BinaryStreamStart(pOriginal, pFileName)), DfmTextToBinary(pText));
end;

function TDfmDocument.FileBytes: TBytes;
var
  VText: TBytes;
begin
  VText := Output;
  if not FIsBinary then
    Exit(VText);
  if BytesEqual(VText, Bytes) then
    Exit(FBinaryBytes);
  Result := WithHeader(FBinaryHeader, DfmTextToBinary(VText));
end;

{ The name with one mark for each run of letters outside ASCII, in capital letters: equal for two names that only a code page can tell apart.
  '' for a name of ASCII letters. }
function SkeletonOf(const pText: string): string;
const
  ANY_LETTERS = #$E000;
begin
  Result := '';
  if HasHighByte(pText) then
    Result := TRegEx.Replace(pText, '[^\x00-\x7F]+', ANY_LETTERS).ToUpperInvariant;
end;

function TDfmDocument.NameText(const pName: string): string;
begin
  Result := if HasHighByte(pName) then DecodeRun(pName, FUtf8, FPage) else pName;
end;

function TDfmDocument.LettersAreKnown: Boolean;
begin
  Result := FUtf8 or (FPage <> nil);
end;

function TDfmDocument.ReferencesTo(const pName: string): TArray<string>;
var
  VObject: TDfmwObject;
  VProp: TDfmwProp;
  VValue, VName: string;

  function NamesIt: Boolean;
  begin
    Result := ContainsText(VValue, pName) and MatchText(pName, VValue.Split(REFERENCE_BREAKS));
    if not Result and HasHighByte(pName) and HasHighByte(VValue) then
      for var VPart: string in NameText(VValue).Split(REFERENCE_BREAKS) do
        Result := Result or IsSameName(VPart, VName);
  end;

begin
  Result := nil;
  VName := NameText(pName);
  for VObject in FObjects do
    if not SameText(VObject.Name, pName) then
      for VProp in VObject.Props do
      begin
        if Bytes[VProp.ValueStart] = Ord('{') then
          Continue; // binary data, a picture for example
        VValue := Slice(VProp.ValueStart, VProp.ValueEnd);
        if NamesIt then
          Result := Result + [VObject.Name + '.' + VProp.Name];
      end;
end;

{ The strings of one property; a word before `=` names the property of a collection item. }
procedure TDfmDocument.CollectStrings(pObject, pProp: Integer; pList: TList<TDfmwString>);
var
  VProp: TDfmwProp;
  VString: TDfmwString;
  VStart: Integer;
  VWord: string;
begin
  VProp := FObjects[pObject].Props[pProp];
  VString.ObjectIndex := pObject;
  VString.Prop := VProp.Name;
  VString.ItemProp := VProp.Name;
  FPos := VProp.ValueStart;
  while FPos < VProp.ValueEnd do
  begin
    VStart := FPos;
    VWord := ReadWord;
    if At('''') or At('#') then
    begin
      VStart := FPos;
      SkipQuoted;
      VString.Text := TextOfLiteral(Slice(VStart, FPos));
      pList.Add(VString);
    end
    else if VWord <> '' then
    begin
      SkipBlanks;
      if At('=') then
        VString.ItemProp := VWord;
    end
    else if FPos = VStart then
      Inc(FPos);
  end;
end;

function TDfmDocument.Strings: TArray<TDfmwString>;
var
  VI, VJ: Integer;
  VList: TList<TDfmwString>;
begin
  if FStrings <> nil then
    Exit(FStrings); // the bytes of the document never change
  VList := TList<TDfmwString>.Create;
  try
    for VI := 0 to High(FObjects) do
      for VJ := 0 to High(FObjects[VI].Props) do
        if Bytes[FObjects[VI].Props[VJ].ValueStart] <> Ord('{') then
          CollectStrings(VI, VJ, VList);
    Result := VList.ToArray;
    FStrings := Result;
  finally
    VList.Free;
  end;
end;

{ TDfmUnitDocument }

constructor TDfmUnitDocument.Create(const pBytes: TBytes; const pFileName: string);
begin
  inherited Create(pBytes, pFileName);
  var VPage: TSourcePage := TSourcePage.OfFile(pFileName, pBytes, spfEdit);
  if VPage.Origin <> spoAscii then
    FPage := VPage.Encoding;
  FLettersKnown := (VPage.Origin = spoAscii) or VPage.Origin.IsDeclared or (VPage.CodePage = Integer(TEncoding.UTF8.CodePage));
  Tokenize;
end;

{ Moves pPos over a comment or directive that starts there. }
function TDfmUnitDocument.SkipComment(var pPos: Integer): Boolean;
var
  VTwo: string;
begin
  VTwo := Slice(pPos, if pPos + 1 < Length(Bytes) then pPos + 2 else pPos + 1);
  Result := VTwo.StartsWith('{') or (VTwo = '(*') or (VTwo = '//');
  if not Result then
    Exit;
  if VTwo = '//' then
    pPos := LineEnd(pPos)
  else if VTwo = '(*' then
  begin
    Inc(pPos, Length(VTwo));
    while (pPos + 1 < Length(Bytes)) and (Slice(pPos, pPos + 2) <> '*)') do
      Inc(pPos);
    Inc(pPos, Length(VTwo));
  end
  else
  begin
    while (pPos < Length(Bytes)) and (Bytes[pPos] <> Ord('}')) do
      Inc(pPos);
    Inc(pPos);
  end;
end;

{ IFDEF of the directive that starts at pStart; '' for a comment. }
function TDfmUnitDocument.DirectiveWord(pStart: Integer): string;
var
  VWord: Integer;
begin
  Result := '';
  VWord := pStart + (if Bytes[pStart] = Ord('{') then 1 else PAREN_COMMENT_LENGTH);
  if (Bytes[pStart] <> Ord('/')) and (VWord < Length(Bytes)) and (Bytes[VWord] = Ord(DIRECTIVE_MARK)) then
    Result := Slice(VWord + 1, SkipWord(VWord + 1));
end;
{ The conditional branches that are open at a position, one `start:branch` each. }
function TDfmUnitDocument.ConditionsAt(pPos: Integer): string;
var
  VComment: TDfmwToken;
  VOpen: TArray<string>;
begin
  VOpen := nil;
  for VComment in FConditionals do
    if VComment.Pos >= pPos then
      Break
    else if MatchText(VComment.Text, CONDITIONAL_OPENS) then
      VOpen := VOpen + [IntToStr(VComment.Pos)]
    else if Length(VOpen) = 0 then
      Continue
    else if MatchText(VComment.Text, CONDITIONAL_BRANCHES) then
      VOpen[High(VOpen)] := VOpen[High(VOpen)] + ':' + IntToStr(VComment.Pos)
    else if MatchText(VComment.Text, CONDITIONAL_CLOSES) then
      SetLength(VOpen, High(VOpen));
  Result := string.Join(' ', VOpen);
end;

{ True when a line at pPos is compiled whenever the class header and the end of its published section are. }
function TDfmUnitDocument.IsSafePlace(pHeader, pStop, pPos: Integer): Boolean;
var
  VComment: TDfmwToken;
  VHeader: string;
begin
  for VComment in FComments do
    if (VComment.Pos < pPos) and (pPos < VComment.Pos + VComment.Len) then
      Exit(False);
  VHeader := ConditionsAt(pHeader);
  Result := (ConditionsAt(pPos) = VHeader) and (ConditionsAt(pStop) = VHeader);
end;

{ The byte after the string literal at pPos (a multi-line literal starts with three or more quotes at a line end). }
function TDfmUnitDocument.SkipString(pPos: Integer): Integer;
var
  VQuotes: Integer;
begin
  VQuotes := 0;
  while (pPos + VQuotes < Length(Bytes)) and (Bytes[pPos + VQuotes] = QUOTE) do
    Inc(VQuotes);
  if (VQuotes >= MULTI_LINE_QUOTES) and Odd(VQuotes) and IsBlank(pPos + VQuotes, LineEnd(pPos)) then
  begin
    Result := LineEnd(pPos);
    while (Result < Length(Bytes)) and (not Slice(Result, LineEnd(Result)).TrimLeft.StartsWith(StringOfChar('''', VQuotes))) do
      Result := LineEnd(Result);
    while (Result < Length(Bytes)) and (Bytes[Result] <> QUOTE) do
      Inc(Result);
    Exit(Result + VQuotes);
  end;
  Result := pPos + 1;
  while (Result < Length(Bytes)) and (Bytes[Result] not in [QUOTE, LF, CR]) do
    Inc(Result);
  Inc(Result);
end;

{ The byte after the identifier or number at pPos, or after one symbol. }
function TDfmUnitDocument.SkipWord(pPos: Integer): Integer;
begin
  Result := pPos;
  while (Result < Length(Bytes)) and IsWordByte(Bytes[Result]) do
    Inc(Result);
  if Result = pPos then
    Inc(Result);
end;

procedure TDfmUnitDocument.Tokenize;
var
  VPos, VStart: Integer;
  VTokens, VComments: TList<TDfmwToken>;
  VToken: TDfmwToken;
begin
  VTokens := TList<TDfmwToken>.Create;
  VComments := TList<TDfmwToken>.Create;
  try
    VPos := BomLength;
    while VPos < Length(Bytes) do
    begin
      VStart := VPos;
      if Bytes[VPos] <= LAST_BLANK then
        Inc(VPos)
      else if SkipComment(VPos) then
      begin
        VToken.Pos := VStart;
        VToken.Len := VPos - VStart;
        VToken.Text := DirectiveWord(VStart);
        VComments.Add(VToken);
        if MatchText(VToken.Text, CONDITIONAL_OPENS) or MatchText(VToken.Text, CONDITIONAL_BRANCHES) or MatchText(VToken.Text, CONDITIONAL_CLOSES) then
          FConditionals := FConditionals + [VToken];
      end
      else
      begin
        VToken.Pos := VPos;
        VPos := if Bytes[VPos] = QUOTE then SkipString(VPos) else SkipWord(VPos);
        if VPos > Length(Bytes) then
          VPos := Length(Bytes);
        VToken.Len := VPos - VToken.Pos;
        VToken.Text := Slice(VToken.Pos, VPos);
        VTokens.Add(VToken);
      end;
    end;
    FTokens := VTokens.ToArray;
    FComments := VComments.ToArray;
  finally
    VComments.Free;
    VTokens.Free;
  end;
end;

{ Index of the `class` token of the class's full declaration, -1 = none. Raises for a second one. }
function TDfmUnitDocument.FindClassHeader(const pClass: string): Integer;
var
  VI: Integer;
begin
  Result := -1;
  for VI := 1 to High(FTokens) - 2 do
    if (FTokens[VI].Text = '=') and SameText(FTokens[VI - 1].Text, pClass) and SameText(FTokens[VI + 1].Text, 'class')
      and (FTokens[VI + 2].Text <> ';') then
    begin
      if Result >= 0 then
        Fail('class ' + pClass + ' is declared more than once (conditional compilation?)');
      Result := VI + 1;
    end;
end;

{ First token after `class`, `class(TForm, IFoo)` or `class sealed (...)`. }
function TDfmUnitDocument.AfterAncestors(pToken: Integer): Integer;
begin
  Result := pToken + 1;
  while (Result <= High(FTokens)) and MatchText(FTokens[Result].Text, ['sealed', 'abstract']) do
    Inc(Result);
  if (Result <= High(FTokens)) and (FTokens[Result].Text = '(') then
  begin
    while (Result <= High(FTokens)) and (FTokens[Result].Text <> ')') do
      Inc(Result);
    Inc(Result);
  end;
end;

{ One `A, B: TType;` at pToken; False at the end of the tokens. }
function TDfmUnitDocument.ReadDecl(var pToken: Integer; var pDecls: TArray<TDfmwDecl>): Boolean;
var
  VFirst, VColon, VI: Integer;
  VDecl: TDfmwDecl;
begin
  VFirst := pToken;
  while (pToken <= High(FTokens)) and (FTokens[pToken].Text <> ':') and (FTokens[pToken].Text <> ';') do
    Inc(pToken);
  VColon := pToken;  // dl:ok index-possibly-out-of-range@4f96 -- REVIEWED 2026-11-23 TT-DFMWRITE: the loop above bounds it: the routine exits when pToken is past High(FTokens), VColon is not above pToken
  VDecl := Default(TDfmwDecl);
  VDecl.Grouped := VColon > VFirst + 1;
  while (pToken <= High(FTokens)) and (FTokens[pToken].Text <> ';') do
    Inc(pToken);  // dl:ok index-possibly-out-of-range@8cb3 -- REVIEWED 2026-11-23 TT-DFMWRITE: the loop above bounds it: the routine exits when pToken is past High(FTokens), VColon is not above pToken
  Result := pToken <= High(FTokens);
  if not Result then
    Exit;
  VDecl.DeclClass := Slice(FTokens[VColon].Pos + 1, FTokens[pToken].Pos).Trim;
  VDecl.Start := FTokens[VFirst].Pos;
  VDecl.Finish := FTokens[pToken].Pos + 1;
  for VI := VFirst to VColon - 1 do
    if FTokens[VI].Text <> ',' then
    begin
      VDecl.Name := FTokens[VI].Text;
      pDecls := pDecls + [VDecl];
    end;
  Inc(pToken);
end;

{ The component declarations; pHeader = index of the `class` token, pStop = position of the first token after them. }
function TDfmUnitDocument.ReadSection(const pClass: string; out pHeader, pStop: Integer): TArray<TDfmwDecl>;
var
  VI: Integer;
begin
  Result := nil;
  pStop := Length(Bytes);
  pHeader := FindClassHeader(pClass);
  if pHeader < 0 then
    Fail('class ' + pClass + ' is not declared in the unit');
  VI := AfterAncestors(pHeader);
  if VI > High(FTokens) then
    Fail('class ' + pClass + ' is not complete');
  while (VI <= High(FTokens)) and (not MatchText(FTokens[VI].Text, MEMBER_STOPS)) do
    if SameText(FTokens[VI].Text, 'published') then
      Inc(VI)
    else if not ReadDecl(VI, Result) then
      Exit;
  if VI <= High(FTokens) then
    pStop := FTokens[VI].Pos;
end;

function TDfmUnitDocument.Declarations(const pClass: string): TArray<TDfmwDecl>;
var
  VHeader, VStop: Integer;
begin
  Result := ReadSection(pClass, VHeader, VStop);
end;

function TDfmUnitDocument.UsesAny(const pUnits: TArray<string>): Boolean;
var
  VToken: TDfmwToken;
  VNameStart: Integer;
begin
  Result := False;
  VNameStart := -1; // -1 = before the uses clause
  for VToken in FTokens do
    if SameText(VToken.Text, WORD_IMPLEMENTATION) then
      Exit
    else if VNameStart < 0 then
      VNameStart := if SameText(VToken.Text, 'uses') then VToken.Pos + VToken.Len else -1
    else if (VToken.Text = ',') or (VToken.Text = ';') then
    begin
      Result := MatchText(Slice(VNameStart, VToken.Pos).Trim, pUnits);
      if Result or (VToken.Text = ';') then
        Exit;
      VNameStart := VToken.Pos + VToken.Len;
    end;
end;

function TDfmUnitDocument.IsWordToken(pIndex: Integer): Boolean;
begin
  Result := InRange(pIndex, 0, High(FTokens)) and (FTokens[pIndex].Text <> '') and
    (CharInSet(FTokens[pIndex].Text[1], ['A'..'Z', 'a'..'z', '_', '&']) or (Ord(FTokens[pIndex].Text[1]) >= FIRST_NON_ASCII));
end;

{ What the open parenthesis or bracket at pOpen makes of everything inside it: an argument list of a call that takes
  field names, a SQL.Add, or an index after a name (DataSet['X'], FieldValues['X'], Fields[..]['X']). }
function TDfmUnitDocument.OpenContext(pOpen: Integer): Integer;
var
  VBefore: string;
  VIndexedName: Boolean;
begin
  Result := STRING_PLAIN;
  if pOpen < 1 then
    Exit;
  VBefore := FTokens[pOpen - 1].Text;
  if FTokens[pOpen].Text = '[' then
  begin
    VIndexedName := IsWordToken(pOpen - 1) and not MatchText(VBefore, NO_INDEX_WORDS) and not MatchText(VBefore, STATEMENT_STOPS);
    if VIndexedName or MatchStr(VBefore, [')', ']', '^']) then
      Result := STRING_FIELD;
  end
  else if MatchText(VBefore, REFERENCE_CALLS) then
    Result := STRING_FIELD
  else if SameText(VBefore, 'Add') and (pOpen >= OFFSET_SQL_CALL) and SameText(FTokens[pOpen - 2].Text, '.')
    and SameText(FTokens[pOpen - OFFSET_SQL_CALL].Text, 'SQL') then
    Result := STRING_SQL;
end;

{ What the assignment whose colon is the token pColon gives its whole right-hand side: Prop := ..., SQL.Text := ... }
function TDfmUnitDocument.AssignContext(pColon: Integer): Integer;
begin
  Result := STRING_PLAIN;
  if pColon < OFFSET_ASSIGN_PROP then
    Exit;
  if MatchText(FTokens[pColon - OFFSET_ASSIGN_PROP].Text, REFERENCE_PROPS) then
    Result := STRING_FIELD
  else if SameText(FTokens[pColon - OFFSET_ASSIGN_PROP].Text, 'Text') and (pColon >= OFFSET_ASSIGN_SQL)
    and SameText(FTokens[pColon - OFFSET_ASSIGN_SQL].Text, 'SQL') then
    Result := STRING_SQL;
end;

{ The kind of reference the token at pIndex (a string, or the name of a constant) is part of: 0 = none, 1 = a field
  reference, 2 = a SQL text. The WHOLE expression counts (1.55 review #6): the walk goes back to the start of the statement,
  out through every parenthesis and bracket the token is inside; the first of them that takes field names decides, else the
  assignment the expression is the right-hand side of. A parenthesis that closed before the token is skipped. }
function TDfmUnitDocument.TokenContext(pIndex: Integer): Integer;
var
  VI, VDepth: Integer;
  VText: string;
begin
  Result := STRING_PLAIN;
  VDepth := 0;
  VI := Min(pIndex, Length(FTokens)) - 1;
  while (VI >= 0) and (Result = STRING_PLAIN) do
  begin
    VText := FTokens[VI].Text;
    if MatchText(VText, STATEMENT_STOPS) then
      Exit;
    if (VText = ')') or (VText = ']') then
      Inc(VDepth)
    else if ((VText = '(') or (VText = '[')) and (VDepth > 0) then
      Dec(VDepth)
    else if (VText = '(') or (VText = '[') then
      Result := OpenContext(VI)
    else if (VDepth = 0) and (VText = '=') and (VI >= 1) and (FTokens[VI - 1].Text = ':') then
      Exit(AssignContext(VI - 1));
    Dec(VI);
  end;
end;

{ The last token of the literal that starts at pFirst: strings and character numbers without a blank between them ('GR'#214'SSE'). }
function TDfmUnitDocument.EndOfLiteral(pFirst: Integer): Integer;
var
  VNext, VAfter: Integer;

  function Touches(pIndex: Integer): Boolean;
  begin
    Result := (pIndex <= High(FTokens)) and (FTokens[pIndex].Pos = FTokens[pIndex - 1].Pos + FTokens[pIndex - 1].Len);
  end;

begin
  Result := pFirst;
  if FTokens[pFirst].Text = CHARACTER_MARK then
    Result := pFirst - 1; // the number behind the mark is read below
  repeat
    VNext := Result + 1;
    VAfter := VNext;
    if (VNext > High(FTokens)) or ((VNext > pFirst) and not Touches(VNext)) then
      Exit;
    if FTokens[VNext].Text = CHARACTER_MARK then
    begin
      Inc(VAfter);
      if Touches(VAfter) and (FTokens[VAfter].Text = DIRECTIVE_MARK) then // #$D6
        Inc(VAfter);
      if not Touches(VAfter) then
        Exit;
    end
    else if not FTokens[VNext].Text.StartsWith('''') then
      Exit;
    Result := VAfter;
  until False;
end;

{ What the literal pFirst..pLast stands for, its strings with one character per byte or decoded. }
function TDfmUnitDocument.LiteralText(pFirst, pLast: Integer; pDecoded: Boolean): string;
var
  VI, VCode: Integer;
  VText: string;
  VAfterString: Boolean;
  VParts: TArray<string>;
begin
  VParts := nil;
  VAfterString := False;
  for VI := pFirst to pLast do
  begin
    VText := FTokens[VI].Text;
    if VText.StartsWith('''') then
    begin
      if VAfterString then
        VParts := VParts + ['''']; // a doubled quote: the tokens are its two sides
      VText := VText.Trim(['''']);
      VParts := VParts + [if pDecoded and HasHighByte(VText) then FPage.GetString(OneBytePerChar(VText)) else VText];
    end
    else if (VText <> CHARACTER_MARK) and (VText <> DIRECTIVE_MARK) and
      TryStrToInt((if FTokens[VI - 1].Text = DIRECTIVE_MARK then DIRECTIVE_MARK else '') + VText, VCode) and InRange(VCode, 1, Ord(High(Char))) then
      VParts := VParts + [Char(VCode)];
    VAfterString := FTokens[VI].Text.StartsWith('''');
  end;
  Result := string.Join('', VParts);
end;

{ The token that names the constant whose value the literal pIndex..pLast is (`Name = 'x';`, `Name: string = 'x';`);
  -1 = the string is no constant. }
function TDfmUnitDocument.ConstName(pIndex, pLast: Integer): Integer;
begin
  Result := -1;
  if (pIndex < OFFSET_CONST) or (pLast >= High(FTokens)) or (FTokens[pLast + 1].Text <> ';') or (FTokens[pIndex - 1].Text <> '=') then
    Exit;
  if (pIndex >= OFFSET_TYPED_CONST) and (FTokens[pIndex - OFFSET_TYPED_CONST + 1].Text = ':') then
    Result := pIndex - OFFSET_TYPED_CONST
  else if FTokens[pIndex - OFFSET_CONST].Text <> ':' then
    Result := pIndex - OFFSET_CONST;
  if not IsWordToken(Result) then
    Result := -1;
end;

function TDfmUnitDocument.NamesInString(const pName: string; pLettersKnown: Boolean): Boolean;
var
  VIndex, VLast, VUse, VConst: Integer;
  VPattern: array[STRING_FIELD..STRING_SQL] of string; // the field as a word; a parameter of its name
  VSkeleton: string;
  VFound: array[STRING_FIELD..STRING_SQL] of Boolean;
  VIsPlain: Boolean; // the name has no letter outside ASCII

  function PatternOf(const pText: string; pContext: Integer): string;
  begin
    Result := NamePattern((if pContext = STRING_SQL then ':(OLD_|NEW_)?' else '(?<!\w)') + TRegEx.Escape(pText) + '(?!\w)');
  end;

  procedure Look(const pText, pOther: string);
  begin
    if VIsPlain and not ContainsText(pText, if pOther = '' then pName else pOther) then
      Exit; // cheap, and true of nearly every string of a unit
    for var VContext: Integer := STRING_FIELD to STRING_SQL do
      VFound[VContext] := VFound[VContext] or TRegEx.IsMatch(pText, if pOther = '' then VPattern[VContext] else PatternOf(pOther, VContext), [roIgnoreCase]);
  end;

  function Refers(pContext: Integer): Boolean;
  begin
    Result := InRange(pContext, STRING_FIELD, STRING_SQL) and VFound[pContext];
  end;

begin
  Result := False;
  for var VContext: Integer := STRING_FIELD to STRING_SQL do
    VPattern[VContext] := PatternOf(pName.ToUpperInvariant, VContext);
  VIsPlain := not HasHighByte(pName);
  VSkeleton := if pLettersKnown and FLettersKnown then '' else SkeletonOf(pName);
  VLast := -1;
  for VIndex := 0 to High(FTokens) do
  begin
    if (VIndex <= VLast) or not (FTokens[VIndex].Text.StartsWith('''') or (FTokens[VIndex].Text = CHARACTER_MARK)) then
      Continue;
    VLast := EndOfLiteral(VIndex);
    VFound[STRING_FIELD] := False;
    VFound[STRING_SQL] := False;
    Look(LiteralText(VIndex, VLast, True).ToUpperInvariant, '');
    if VSkeleton <> '' then
      Look(SkeletonOf(LiteralText(VIndex, VLast, False)), VSkeleton);
    if not VFound[STRING_FIELD] and not VFound[STRING_SQL] then
      Continue;
    if Refers(TokenContext(VIndex)) then
      Exit(True);
    { a constant: every place its name stands in }
    VConst := ConstName(VIndex, VLast);
    if VConst < 0 then
      Continue;
    for VUse := 0 to High(FTokens) do
      if (VUse <> VConst) and HasName(FTokens[VUse].Text, FTokens[VConst].Text, '') and Refers(TokenContext(VUse)) then
        Exit(True);
  end;
end;

{ Whether a token is the name, read byte by byte or as the page of the unit says. A hard space is a blank to the compiler: it ends a name.
  pSkeleton <> '': a token that only a code page could tell from the name counts too. }
function TDfmUnitDocument.HasName(const pToken, pName, pSkeleton: string): Boolean;
begin
  Result := SameText(pToken, pName);
  if Result or not HasHighByte(pToken) then
    Exit;
  var VText: string := FPage.GetString(OneBytePerChar(pToken));
  if pToken.StartsWith('''') then
    Exit(IsSameName(VText, pName));
  for var VPart: string in VText.Split([HARD_SPACE, BYTE_ORDER_MARK]) do
    if IsSameName(VPart, pName) then
      Exit(True);
  Result := IsSameName(pToken, pName) or ((pSkeleton <> '') and (SkeletonOf(pToken) = pSkeleton));
end;

function TDfmUnitDocument.CountName(const pName, pSkeleton: string): Integer;
var
  VToken: TDfmwToken;
begin
  Result := 0;
  for VToken in FTokens do
    if HasName(VToken.Text, pName, pSkeleton) then
      Inc(Result);
end;

function TDfmUnitDocument.Mentions(const pText: string): Integer;
begin
  Result := CountName(pText, '');
end;

function TDfmUnitDocument.UsesOf(pForm: TDfmDocument; const pName: string): Integer;
var
  VSkeleton: string;
begin
  VSkeleton := if pForm.LettersAreKnown and FLettersKnown then '' else SkeletonOf(pName);
  Result := Max(CountName(pName, VSkeleton), CountName(pForm.NameText(pName), VSkeleton));
end;

function TDfmUnitDocument.MayDeclare(const pName: string): Boolean;
const
  DECLARING_WORDS: array[0..12] of string = ('procedure', 'function', 'constructor', 'destructor', 'property', 'var', 'const', 'type',
    'label', 'uses', 'unit', 'threadvar', 'resourcestring');
var
  VI, VNext: Integer;
  VBefore: string;
begin
  Result := False;
  for VI := 1 to High(FTokens) do
  begin
    if not SameText(FTokens[VI].Text, pName) then
      Continue;
    VBefore := FTokens[VI - 1].Text;
    if MatchText(VBefore, DECLARING_WORDS) then
      Exit(True);
    { `A, Name, B: T` -- the list ends in a colon that is not the one of `:=` }
    VNext := VI + 1;
    while (VNext < High(FTokens)) and (FTokens[VNext].Text = ',') do
      Inc(VNext, 2); // the comma and the next name
    if (VNext < High(FTokens)) and (FTokens[VNext].Text = ':') and (FTokens[VNext + 1].Text <> '=') then
      Exit(True);
    { `Name = 1;` after another constant or type }
    if (VBefore = ';') and (VI < High(FTokens)) and (FTokens[VI + 1].Text = '=') then
      Exit(True);
  end;
end;

{ Raises when other code is on the lines of pStart..pFinish; a comment after it may be. }
procedure TDfmUnitDocument.CheckLineOfItsOwn(pStart, pFinish: Integer; const pName: string);
var
  VToken: TDfmwToken;
begin
  for VToken in FTokens do
    if ((VToken.Pos >= pFinish) and (VToken.Pos < LineEnd(pFinish))) or ((VToken.Pos < pStart) and (VToken.Pos >= LineStart(pStart))) then
      Fail('the declaration before ' + pName + ' shares its line with other code');
  if EolAt(pFinish) = '' then
    Fail('the declaration before ' + pName + ' is on a line without a line end');
end;

procedure TDfmUnitDocument.AddField(const pClass, pName, pFieldClass: string; const pAfter: TArray<string>);
var
  VDecls: TArray<TDfmwDecl>;
  VI, VPass, VHeader, VStop, VStart, VFinish: Integer;
  VIndent: string;
begin
  VDecls := ReadSection(pClass, VHeader, VStop);
  { the class header, when no declaration is a safe neighbour }
  VStart := FTokens[VHeader - 2].Pos;
  VI := AfterAncestors(VHeader) - 1;  // dl:ok index-possibly-out-of-range@d63d -- REVIEWED 2026-11-23 DFMWFIX: ReadSection raises when AfterAncestors is past the last token
  VFinish := FTokens[VI].Pos + FTokens[VI].Len;
  VIndent := if Length(VDecls) = 0 then IndentAt(VStart) + STEP else IndentAt(VDecls[0].Start);
  { the last named declaration wins over the last of all }
  for VPass := 0 to 1 do
    for var Item in VDecls do
      if ((VPass = 0) or MatchText(Item.Name, pAfter)) and IsSafePlace(FTokens[VHeader].Pos, VStop, LineEnd(Item.Finish)) then
      begin
        VStart := Item.Start;
        VFinish := Item.Finish;
        VIndent := IndentAt(VStart);
      end;
  if not IsSafePlace(FTokens[VHeader].Pos, VStop, LineEnd(VFinish)) then
    Fail('no place to declare ' + pName + ' that is outside a conditional ($IF..$ENDIF) or comment of ' + pClass);
  CheckLineOfItsOwn(VStart, VFinish, pName);
  Edit(LineEnd(VFinish), 0, VIndent + pName + ': ' + pFieldClass + ';' + EolAt(VFinish));
end;

procedure TDfmUnitDocument.SetFieldClass(const pClass, pName, pOldClass, pNewClass: string);
var
  VDecls: TArray<TDfmwDecl>;
  VIdx, VAt: Integer;
  VText: string;
begin
  VDecls := Declarations(pClass);
  VIdx := IndexOfDecl(VDecls, pName);
  if VIdx < 0 then
    Fail(pName + ' is not declared in ' + pClass);
  if VDecls[VIdx].Grouped then
    Fail('the declaration of ' + pName + ' shares its type with other fields');
  if not SameText(VDecls[VIdx].DeclClass, pOldClass) then
    Fail('the declaration of ' + pName + ' says ' + VDecls[VIdx].DeclClass + ', the DFM ' + pOldClass);
  VText := Slice(VDecls[VIdx].Start, VDecls[VIdx].Finish);
  VAt := VText.LastIndexOf(VDecls[VIdx].DeclClass);
  Edit(VDecls[VIdx].Finish - (Length(VText) - VAt), Length(VDecls[VIdx].DeclClass), pNewClass);
end;

procedure TDfmUnitDocument.RemoveField(const pClass, pName: string);
var
  VDecls: TArray<TDfmwDecl>;
  VIdx, VStart: Integer;
begin
  VDecls := Declarations(pClass);
  VIdx := IndexOfDecl(VDecls, pName);
  if VIdx < 0 then
    Exit;
  if VDecls[VIdx].Grouped then
    Fail('the declaration of ' + pName + ' shares its type with other fields');
  CheckWholeLine(VDecls[VIdx].Start, VDecls[VIdx].Finish, 'the declaration of ' + pName);
  VStart := LineStart(VDecls[VIdx].Start);
  Edit(VStart, LineEnd(VDecls[VIdx].Finish) - VStart, '');
end;

{ Where the routines of the unit end: the position of its final `end.`, or of the `begin` that end closes (a unit whose
  initialization is written `begin ... end.`). Blocks are paired from the top: begin / try / case / asm and the type
  bodies (record, class, object, interface with a body) each have an `end`; the `case` of a variant record has none. }
function TDfmUnitDocument.UnitCodeEnd: Integer;
var
  VStack: TArray<Integer>;
  VI, VAfter: Integer;
  VText: string;
  VOpens: Boolean;
begin
  Result := -1;
  VStack := nil;
  for VI := 0 to High(FTokens) do
  begin
    VText := FTokens[VI].Text;
    if SameText(VText, WORD_END) then
    begin
      if (VI < High(FTokens)) and (FTokens[VI + 1].Text = '.') then
      begin
        if Length(VStack) = 0 then
          Exit(FTokens[VI].Pos);
        if (Length(VStack) = 1) and SameText(FTokens[VStack[0]].Text, WORD_BEGIN) then
          Exit(FTokens[VStack[0]].Pos);
        Break;
      end;
      if Length(VStack) = 0 then
        Break;
      SetLength(VStack, Length(VStack) - 1);
      Continue;
    end;
    VOpens := MatchText(VText, BLOCK_STARTS);
    { a variant part: `case` directly inside a record }
    if VOpens and SameText(VText, 'case') and (Length(VStack) > 0) and SameText(FTokens[VStack[High(VStack)]].Text, WORD_RECORD) then
      VOpens := False;
    if (not VOpens) and SameText(VText, WORD_RECORD) then
      { every record has a body, but the generic constraint `<T: record>` }
      VOpens := (VI >= High(FTokens)) or not MatchStr(FTokens[VI + 1].Text, ['>', ',', ';', ')'])
    else if (not VOpens) and MatchText(VText, TYPE_BLOCK_STARTS) and (VI > 0) and ((FTokens[VI - 1].Text = '=') or SameText(FTokens[VI - 1].Text, 'packed')) then
    begin
      { `class;` `class(TBase);` `class of T` and `interface;` have no body }
      VAfter := AfterAncestors(VI);
      VOpens := (VAfter <= High(FTokens)) and (FTokens[VAfter].Text <> ';') and not SameText(FTokens[VAfter].Text, 'of');
    end;
    if VOpens then
      VStack := VStack + [VI];
  end;
  Fail('the blocks of the unit do not pair up to its final end.: the place for a new method cannot be told');
end;

procedure TDfmUnitDocument.AddMethod(const pClass, pName, pParams, pBody: string);
var
  VDecls: TArray<TDfmwDecl>;
  VHeader, VStop, VLine, VI, VImpl, VAt: Integer;
  VIndent, VEol, VHead: string;
begin
  VDecls := ReadSection(pClass, VHeader, VStop);
  if Mentions(pName) > 0 then
    Fail('the unit already has ' + pName);
  if VStop >= Length(Bytes) then
    Fail('class ' + pClass + ' is not complete');
  VLine := LineStart(VStop);
  if not IsBlank(VLine, VStop) then
    Fail('no line of its own to declare ' + pName + ' in ' + pClass);
  if not IsSafePlace(FTokens[VHeader].Pos, VStop, VLine) then
    Fail('no place to declare ' + pName + ' that is outside a conditional ($IF..$ENDIF) or comment of ' + pClass);
  VEol := EolAt(VStop);
  if VEol = '' then
    Fail('the class ' + pClass + ' ends on a line without a line end');
  VIndent := if Length(VDecls) > 0 then IndentAt(VDecls[0].Start) else IndentAt(FTokens[VHeader - 2].Pos) + STEP;
  for VI := 0 to High(FTokens) do
    if (FTokens[VI].Pos = VStop) and MatchText(FTokens[VI].Text, ['procedure', 'function', 'class', 'constructor', 'destructor', 'property']) then
      VIndent := IndentAt(VStop);
  VHead := 'procedure ' + pName + '(' + pParams + ');';
  Edit(VLine, 0, VIndent + VHead + VEol);
  { the method: before initialization / finalization, else before the final end. }
  VImpl := -1;
  VAt := -1;
  for VI := 0 to High(FTokens) do
    if SameText(FTokens[VI].Text, WORD_IMPLEMENTATION) then
      VImpl := VI
    else if (VImpl >= 0) and MatchText(FTokens[VI].Text, ['initialization', 'finalization']) then
    begin
      VAt := FTokens[VI].Pos;
      Break;
    end
    else if (VImpl >= 0) and SameText(FTokens[VI].Text, WORD_END) and (VI < High(FTokens)) and (FTokens[VI + 1].Text = '.') then
      VAt := UnitCodeEnd;
  if VAt < 0 then
    Fail('the unit has no implementation section with a final end.');
  VLine := LineStart(VAt);
  if not IsBlank(VLine, VAt) or (ConditionsAt(VAt) <> '') then
    Fail('no line of its own outside a conditional for the method ' + pName);
  Edit(VLine, 0, 'procedure ' + pClass + '.' + pName + '(' + pParams + ');' + VEol + 'begin' + VEol +
    pBody.Replace(#13#10, #10).Replace(#10, VEol) + WORD_END + ';' + VEol + VEol);
end;

{ ---- files ---- }

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result := (Length(pA) = Length(pB)) and ((Length(pA) = 0) or CompareMem(@pA[0], @pB[0], Length(pA)));
end;

{ pName, or pName with a number when that file exists. }
function FreeName(const pName: string): string;
var
  VNumber: Integer;
begin
  Result := pName;
  VNumber := 0;
  while TFile.Exists(Result) do
  begin
    Inc(VNumber);
    Result := pName + '-' + IntToStr(VNumber);
  end;
end;

function BackupName(const pFile: string): string;
begin
  Result := FreeName(pFile + BACKUP_STAMP + FormatDateTime('yyyymmdd-hhnnss', Now));
end;

function SwapFile(const pFile, pNew, pBackup: string): Boolean;
begin
  Result := if Assigned(DfmwReplaceFileHook) then DfmwReplaceFileHook(pFile, pNew, pBackup)
    else ReplaceFile(PChar(pFile), PChar(pNew), PChar(pBackup), 0, nil, nil);
end;

{ Removes the files a replacement made, but not while the file itself is missing: they are its only copies then. }
procedure DropTemporary(const pFile, pNew, pOld: string);
begin
  if not TFile.Exists(pFile) then
    Exit;
  System.SysUtils.DeleteFile(pNew); // False when it took the place of pFile
  System.SysUtils.DeleteFile(pOld);
end;

{ Makes a file that does not exist (any more), whole or not at all. }
procedure CreateBytes(const pFile: string; const pBytes: TBytes);
var
  VNew: string;
  VError: Cardinal;
begin
  VNew := FreeName(pFile + NEW_FILE_STAMP);
  TFile.WriteAllBytes(VNew, pBytes);
  if RenameFile(VNew, pFile) then
    Exit;
  VError := GetLastError;
  System.SysUtils.DeleteFile(VNew); // the backup has the same bytes
  RaiseLastOSError(VError);
end;
{ Writes a new file beside the old one and puts it in its place: a stopped process never leaves half a file. With a name
  for the old file ReplaceFile never removes it; when it fails half way (ERROR_UNABLE_TO_MOVE_REPLACEMENT_2) the old file
  gets its own name back, or is made again from pOldBytes. }
procedure ReplaceBytes(const pFile: string; const pBytes, pOldBytes: TBytes);
var
  VNew, VOld: string;
  VError: Cardinal;
begin
  VNew := FreeName(pFile + NEW_FILE_STAMP);
  VOld := FreeName(pFile + OLD_FILE_STAMP);
  try
    TFile.WriteAllBytes(VNew, pBytes);
    if SwapFile(pFile, VNew, VOld) then
      Exit;
    VError := GetLastError;
    if not (TFile.Exists(pFile) or RenameFile(VOld, pFile)) then
      CreateBytes(pFile, pOldBytes);
    RaiseLastOSError(VError);
  finally
    DropTemporary(pFile, VNew, VOld);
  end;
end;


{ Raises when a file cannot be opened for writing, before anything is written. }
procedure CheckWritable(const pOutput: TDfmwOutput);
var
  VFile: TFileStream;
begin
  if not SameBytes(TSourceFile.ReadAllBytes(pOutput.FileName), pOutput.OldBytes) then
    raise EDfmWriteError.Create('the file changed since it was read: ' + pOutput.FileName);
  try
    VFile := TFileStream.Create(pOutput.FileName, fmOpenReadWrite or fmShareDenyWrite);
    VFile.Free;
  except
    on E: EStreamError do
      Exception.RaiseOuterException(EDfmWriteError.Create('the file cannot be written: ' + pOutput.FileName + ' (' + E.Message + ')'));
  end;
end;

{ True when the file can be read and has the old bytes. }
function HasOldBytes(const pOutput: TDfmwOutput): Boolean;
begin
  try
    Result := SameBytes(TSourceFile.ReadAllBytes(pOutput.FileName), pOutput.OldBytes);
  except
    on EInOutError do
      Result := False;
    on EStreamError do
      Result := False;
  end;
end;

{ Puts the old bytes back, whether the file exists or not; '' or what went wrong. }
function Restore(const pOutput: TDfmwOutput): string;
begin
  Result := '';
  try
    if not TFile.Exists(pOutput.FileName) then
      CreateBytes(pOutput.FileName, pOutput.OldBytes)
    else if not HasOldBytes(pOutput) then
      ReplaceBytes(pOutput.FileName, pOutput.OldBytes, pOutput.OldBytes);
  except
    on E: Exception do
      Result := if HasOldBytes(pOutput) then '' else '; NOT restored (use its backup): ' + pOutput.FileName + ' (' + E.Message + ')';
  end;
end;


{ Restores pOutputs[0..pLast]; says so when every file has its old bytes. }
function RestoreAll(const pOutputs: TArray<TDfmwOutput>; pLast: Integer): string;
var
  VI: Integer;
  VStates: TArray<string>;
begin
  VStates := nil;
  for VI := 0 to pLast do
    VStates := VStates + [Restore(pOutputs[VI])];
  Result := string.Join('', VStates);
  if Result = '' then
    Result := ' -- undone';
end;

{ Writes all files or none: a failure restores those already written. }
procedure WriteAll(const pOutputs: TArray<TDfmwOutput>; const pBackups: TArray<string>);
var
  VI: Integer;
begin
  for VI := 0 to High(pOutputs) do
    try
      ReplaceBytes(pOutputs[VI].FileName, pOutputs[VI].NewBytes, pOutputs[VI].OldBytes);
    except
      on E: Exception do
        Exception.RaiseOuterException(EDfmWriteError.Create('the write of ' + pOutputs[VI].FileName + ' failed: ' + E.Message + RestoreAll(pOutputs, VI)
          + '; ' + string.Join('; ', pBackups)));
    end;
end;

function WriteOutputs(const pOutputs: TArray<TDfmwOutput>): TArray<string>;
var
  VOutput: TDfmwOutput;
begin
  Result := nil;
  for VOutput in pOutputs do
  begin
    CheckWritable(VOutput);
    var VForeign: string := TSourcePage.WriteRefusal(VOutput.FileName, VOutput.OldBytes); { 2.13 }
    if VForeign <> '' then
      raise EDfmWriteRefusal.Create(VOutput.FileName, 'encoding-mismatch', VForeign);
  end;
  for VOutput in pOutputs do
  begin
    Result := Result + [BackupName(VOutput.FileName)];
    TFile.WriteAllBytes(Result[High(Result)], VOutput.OldBytes);
  end;
  WriteAll(pOutputs, Result);
end;

procedure ReplaceOutputs(const pOutputs: TArray<TDfmwOutput>; const pKeptIn: TArray<string>);
var
  VOutput: TDfmwOutput;
begin
  for VOutput in pOutputs do
    CheckWritable(VOutput);
  WriteAll(pOutputs, pKeptIn);
end;

end.
