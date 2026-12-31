unit DRagLint.Visual.StandardClasses;

{ drag-lint 2.11: the ancestors of the components that come with Delphi, for a run without a library index. A user of an old Delphi often has
  none, and a form of standard controls says enough. The list was read from the sources of Delphi 13. The names and kinds of the controls of
  Delphi 5 are the same; an ancestor in between can be newer than the Delphi of the project, which changes nothing about the kind. }

interface

/// <summary>The ancestor of a component that comes with Delphi.</summary>
/// <param name="pClass">The class, any case, also with its unit in front.</param>
/// <returns>'' for every other class. Every class with an answer is TComponent or descends from it; the last answer of a chain is TPersistent.</returns>
/// <remarks>By name only: a class of the program or of another library with the same name must be looked up first.</remarks>
function StandardAncestor(const pClass: string): string;

/// <summary>The published properties that decide how a control looks, for the classes of nearly every form.</summary>
/// <param name="pClass">The class, any case.</param>
/// <param name="pProps">name=default, separated by commas; can be '' for a class of the table.</param>
/// <returns>False for a class that is not in the table: its properties are not known without a library index.</returns>
/// <remarks>By name only, as StandardAncestor. Delphi 5 to 13 agree about what is said here.</remarks>
function StandardProps(const pClass: string; out pProps: string): Boolean;

implementation

uses
  System.Generics.Collections,
  System.SysUtils;

const
  { class=ancestor }
  STANDARD_CLASSES =
    'TAbstractSocket=TComponent TAction=TCustomAction TActionList=TCustomActionList TActivityIndicator=TCustomActivityIndicator ' +
    'TADOCommand=TComponent TADOConnection=TCustomConnection TADODataSet=TCustomADODataSet TADOQuery=TCustomADODataSet ' +
    'TADOStoredProc=TCustomADODataSet TADOTable=TCustomADODataSet TADTField=TObjectField TAggregateField=TField TAnimate=TWinControl ' +
    'TApplication=TComponent TApplicationEvents=TCustomApplicationEvents TArrayField=TObjectField TAutoIncField=TIntegerField ' +
    'TBalloonHint=TCustomHint TBaseImageList=TComponent TBaseNavigator=TCustomPanel TBaseProvider=TCustomProvider TBasicAction=TComponent ' +
    'TBatchMove=TComponent TBCDField=TNumericField TBDEDataSet=TDataSet TBevel=TGraphicControl TBinaryField=TField TBitBtn=TCustomButton ' +
    'TBlobField=TField TBooleanField=TField TBoundLabel=TCustomLabel TBrowseForFolder=TCommonDialogAction TButton=TCustomButton ' +
    'TButtonControl=TWinControl TButtonedEdit=TCustomButtonedEdit TButtonGroup=TCustomControl TByteField=TIntegerField TBytesField=TBinaryField ' +
    'TCalendar=TCustomGrid TCard=TCustomPanel TCardPanel=TCustomCardPanel TCategoryButtons=TCustomControl TCategoryPanel=TCustomCategoryPanel ' +
    'TCategoryPanelGroup=TCustomCategoryPanelGroup TCategoryPanelSurface=TCustomTransparentControl TCheckBox=TCustomCheckBox ' +
    'TCheckListBox=TCustomCheckListBox TClientDataSet=TCustomClientDataSet TClientSocket=TCustomSocket TColorBox=TCustomColorBox ' +
    'TColorDialog=TCommonDialog TColorGrid=TCustomControl TColorListBox=TCustomColorListBox TColorSelect=TCommonDialogAction ' +
    'TColumnsWrapper=TComponent TComboBox=TCustomComboBox TComboBoxEx=TCustomComboBoxEx TComboButton=TSpeedButton TCommonCalendar=TWinControl ' +
    'TCommonDialog=TComponent TCommonDialogAction=TCustomAction TComponent=TPersistent TConnectionBroker=TCustomRemoteServer ' +
    'TContainedAction=TBasicAction TContainedActionList=TComponent TControl=TComponent TControlAction=TCustomControlAction ' +
    'TControlBar=TCustomControlBar TCoolBar=TToolWindow TCurrencyField=TFloatField TCustomAction=TContainedAction ' +
    'TCustomActionList=TContainedActionList TCustomActiveForm=TCustomForm TCustomActivityIndicator=TCustomControl TCustomADODataSet=TDataSet ' +
    'TCustomApplicationEvents=TComponent TCustomButton=TButtonControl TCustomButtonedEdit=TCustomEdit TCustomCardPanel=TCustomPanel ' +
    'TCustomCategoryPanel=TCustomPanel TCustomCategoryPanelGroup=TScrollingWinControl TCustomCheckBox=TButtonControl ' +
    'TCustomCheckListBox=TCustomListBox TCustomClientDataSet=TDataSet TCustomColorBox=TCustomComboBox TCustomColorListBox=TCustomListBox ' +
    'TCustomCombo=TCustomListControl TCustomComboBox=TCustomCombo TCustomComboBoxEx=TCustomCombo TCustomConnection=TComponent ' +
    'TCustomControl=TWinControl TCustomControlAction=TCustomAction TCustomControlBar=TCustomControl TCustomDBGrid=TCustomGrid ' +
    'TCustomDBLookupComboBox=TDBLookupControl TCustomDockForm=TCustomForm TCustomDrawGrid=TCustomGrid TCustomEdit=TWinControl ' +
    'TCustomFileDialog=TComponent TCustomFileOpenDialog=TCustomFileDialog TCustomFileSaveDialog=TCustomFileDialog TCustomFlowPanel=TCustomPanel ' +
    'TCustomForm=TScrollingWinControl TCustomFrame=TScrollingWinControl TCustomGestureManager=TComponent TCustomGrid=TCustomControl ' +
    'TCustomGridPanel=TCustomPanel TCustomGroupBox=TCustomControl TCustomHeaderControl=TWinControl TCustomHint=TComponent ' +
    'TCustomHintWindow=TCustomControl TCustomHotKey=TWinControl TCustomImageList=TBaseImageList TCustomLabel=TGraphicControl ' +
    'TCustomLabeledEdit=TCustomMaskEdit TCustomLinkLabel=TWinControl TCustomListBox=TCustomMultiSelectListControl TCustomListControl=TWinControl ' +
    'TCustomListView=TCustomMultiSelectListControl TCustomMaskEdit=TCustomEdit TCustomMemo=TCustomEdit ' +
    'TCustomMultiSelectListControl=TCustomListControl TCustomNumberBox=TCustomEdit TCustomOutline=TCustomGrid TCustomPanel=TCustomControl ' +
    'TCustomPanningWindow=TCustomControl TCustomProvider=TComponent TCustomRadioGroup=TCustomGroupBox TCustomRelativePanel=TCustomPanel ' +
    'TCustomRemoteServer=TCustomConnection TCustomResolver=TComponent TCustomRichEdit=TCustomMemo TCustomServerSocket=TCustomSocket ' +
    'TCustomSocket=TAbstractSocket TCustomSpeedButton=TGraphicControl TCustomSplitView=TCustomPanel TCustomSQLDataSet=TDataSet ' +
    'TCustomStackPanel=TCustomPanel TCustomStaticText=TWinControl TCustomStatusBar=TWinControl TCustomTabControl=TWinControl ' +
    'TCustomTaskDialog=TComponent TCustomToggleSwitch=TCustomControl TCustomTransparentControl=TCustomControl TCustomTrayIcon=TComponent ' +
    'TCustomTreeView=TWinControl TCustomUpDown=TWinControl TDatabase=TCustomConnection TDataModule=TComponent TDataSet=TComponent ' +
    'TDataSetAction=TAction TDataSetCancel=TDataSetAction TDataSetDelete=TDataSetAction TDataSetEdit=TDataSetAction TDataSetField=TObjectField ' +
    'TDataSetFirst=TDataSetAction TDataSetInsert=TDataSetAction TDataSetLast=TDataSetAction TDataSetNext=TDataSetAction ' +
    'TDataSetPost=TDataSetAction TDataSetPrior=TDataSetAction TDataSetProvider=TBaseProvider TDataSetRefresh=TDataSetAction ' +
    'TDataSetResolver=TCustomResolver TDataSetUpdateObject=TComponent TDataSource=TComponent TDateField=TDateTimeField TDateTimeField=TField ' +
    'TDateTimePicker=TCommonCalendar TDBBoundLabel=TBoundLabel TDBCheckBox=TCustomCheckBox TDBComboBox=TCustomComboBox TDBCtrlGrid=TWinControl ' +
    'TDBCtrlPanel=TWinControl TDBDataSet=TBDEDataSet TDBEdit=TCustomLabeledEdit TDBGrid=TCustomDBGrid TDBGridInplaceEdit=TInplaceEditList ' +
    'TDBImage=TCustomControl TDBLabeledEdit=TDBEdit TDBListBox=TCustomListBox TDBLookupCombo=TCustomEdit ' +
    'TDBLookupComboBox=TCustomDBLookupComboBox TDBLookupControl=TCustomControl TDBLookupList=TCustomDBGrid TDBLookupListBox=TDBLookupControl ' +
    'TDBMemo=TCustomMemo TDBNavigator=TBaseNavigator TDBRadioGroup=TCustomRadioGroup TDBRichEdit=TCustomRichEdit TDBText=TCustomLabel ' +
    'TDdeClientConv=TComponent TDdeClientItem=TComponent TDdeMgr=TComponent TDdeServerConv=TComponent TDdeServerItem=TComponent ' +
    'TDdeSrvrConv=TComponent TDdeSrvrItem=TComponent TDirectoryListBox=TCustomListBox TDirectoryOutline=TCustomOutline ' +
    'TDockClientInfo=TComponent TDockTabSet=TTabSet TDragImageList=TCustomImageList TDrawGrid=TCustomDrawGrid TDriveComboBox=TCustomComboBox ' +
    'TEdit=TCustomEdit TEditAction=TAction TEditCopy=TEditAction TEditCut=TEditAction TEditDelete=TEditAction TEditPaste=TEditAction ' +
    'TEditSelectAll=TEditAction TEditUndo=TEditAction TExtendedField=TNumericField TFDAdaptedDataSet=TFDDataSet TFDAutoIncField=TAutoIncField ' +
    'TFDCommand=TFDCustomCommand TFDComponent=TComponent TFDConnection=TFDCustomConnection TFDCustomCommand=TFDComponent ' +
    'TFDCustomConnection=TCustomConnection TFDCustomEventAlerter=TFDComponent TFDCustomLocalSQL=TFDComponent TFDCustomManager=TFDComponent ' +
    'TFDCustomMemTable=TFDAdaptedDataSet TFDCustomQuery=TFDRdbmsDataSet TFDCustomSchemaAdapter=TFDComponent TFDCustomStoredProc=TFDRdbmsDataSet ' +
    'TFDCustomTableAdapter=TFDComponent TFDCustomTransaction=TFDComponent TFDCustomUpdateObject=TFDComponent TFDDataSet=TDataSet ' +
    'TFDEventAlerter=TFDCustomEventAlerter TFDManager=TFDCustomManager TFDMemTable=TFDCustomMemTable TFDMetaInfoCommand=TFDCustomCommand ' +
    'TFDMetaInfoQuery=TFDRdbmsDataSet TFDQuery=TFDCustomQuery TFDRdbmsDataSet=TFDAdaptedDataSet TFDSchemaAdapter=TFDCustomSchemaAdapter ' +
    'TFDSQLTimeIntervalField=TField TFDStoredProc=TFDCustomStoredProc TFDTable=TFDCustomQuery TFDTableAdapter=TFDCustomTableAdapter ' +
    'TFDTransaction=TFDCustomTransaction TFDUpdateSQL=TFDCustomUpdateObject TFDXMLField=TWideMemoField TField=TComponent ' +
    'TFileAction=TCommonDialogAction TFileExit=TCustomAction TFileListBox=TCustomListBox TFileOpen=TFileAction ' +
    'TFileOpenDialog=TCustomFileOpenDialog TFileOpenWith=TFileOpen TFilePageSetup=TCommonDialogAction TFilePrintSetup=TCommonDialogAction ' +
    'TFileSaveAs=TFileAction TFileSaveDialog=TCustomFileSaveDialog TFilterComboBox=TCustomComboBox TFindDialog=TCommonDialog ' +
    'TFloatField=TNumericField TFlowPanel=TCustomFlowPanel TFMTBCDField=TNumericField TFontDialog=TCommonDialog TFontEdit=TCommonDialogAction ' +
    'TForm=TCustomForm TFrame=TCustomFrame TGauge=TGraphicControl TGlyph=TCustomControl TGlyphList=TImageList TGraphicControl=TControl ' +
    'TGraphicField=TBlobField TGridPanel=TCustomGridPanel TGroupBox=TCustomGroupBox TGroupButton=TRadioButton TGuidField=TStringField ' +
    'THeader=TCustomControl THeaderControl=TCustomHeaderControl THelpAction=TAction THelpContents=THelpAction THelpContextAction=THelpAction ' +
    'THelpOnHelp=THelpAction THelpTopicSearch=THelpAction THintAction=TCustomAction THintWindow=TCustomControl THotKey=TCustomHotKey ' +
    'TIDispatchField=TInterfaceField TImage=TGraphicControl TImageList=TDragImageList TInplaceEdit=TCustomMaskEdit TInplaceEditList=TInplaceEdit ' +
    'TIntegerField=TNumericField TInterfaceField=TField TLabel=TCustomLabel TLabeledEdit=TCustomLabeledEdit TLargeintField=TNumericField ' +
    'TLargeUIntField=TNumericField TLinkLabel=TCustomLinkLabel TListBox=TCustomListBox TListView=TCustomListView TLongWordField=TNumericField ' +
    'TMainMenu=TMenu TMaskEdit=TCustomMaskEdit TMediaPlayer=TCustomControl TMemo=TCustomMemo TMemoField=TBlobField TMenu=TComponent ' +
    'TMenuItem=TComponent TMonthCalendar=TCommonCalendar TMultiCaster=TComponent TNavButton=TSpeedButton TNestedTable=TBDEDataSet ' +
    'TNotebook=TCustomControl TNumberBox=TCustomNumberBox TNumericField=TField TObjectField=TField TOleContainer=TCustomControl ' +
    'TOleControl=TWinControl TOpenDialog=TCommonDialog TOpenPictureDialog=TOpenDialog TOpenTextFileDialog=TOpenDialog TOutline=TCustomOutline ' +
    'TPacketDataSet=TCustomClientDataSet TPage=TCustomControl TPageControl=TCustomTabControl TPageScroller=TWinControl ' +
    'TPageSetupDialog=TCommonDialog TPaintBox=TGraphicControl TPanel=TCustomPanel TPathLabel=TCustomLabel TPopupDataList=TDBLookupListBox ' +
    'TPopupGrid=TDBLookupList TPopupListbox=TCustomListBox TPopupMenu=TMenu TPrintDialog=TCommonDialog TPrintDlg=TCommonDialogAction ' +
    'TPrinterSetupDialog=TCommonDialog TProgressBar=TWinControl TProvider=TDataSetProvider TQuery=TDBDataSet TRadioButton=TButtonControl ' +
    'TRadioGroup=TCustomRadioGroup TRDSConnection=TCustomConnection TRedirectorWindow=TWinControl TReferenceField=TDataSetField ' +
    'TRelativePanel=TCustomRelativePanel TReplaceDialog=TFindDialog TRichEdit=TCustomRichEdit TSaveDialog=TOpenDialog ' +
    'TSavePictureDialog=TOpenPictureDialog TSaveTextFileDialog=TOpenTextFileDialog TScreen=TComponent TScrollBar=TWinControl ' +
    'TScrollBox=TScrollingWinControl TScroller=TCustomControl TScrollingWinControl=TWinControl TScrollWindow=TWinControl ' +
    'TSearchAction=TCommonDialogAction TSearchBox=TEdit TSearchFind=TSearchAction TSearchFindFirst=TSearchFind TSearchFindNext=TCustomAction ' +
    'TSearchReplace=TSearchAction TServerSocket=TCustomServerSocket TSession=TComponent TShape=TGraphicControl TShortintField=TIntegerField ' +
    'TSilentPaintPanel=TPanel TSingleField=TNumericField TSmallintField=TIntegerField TSpeedButton=TCustomSpeedButton TSpinButton=TWinControl ' +
    'TSpinEdit=TCustomEdit TSplitter=TGraphicControl TSplitView=TCustomSplitView TSQLConnection=TCustomConnection TSQLDataSet=TCustomSQLDataSet ' +
    'TSQLMonitor=TComponent TSQLQuery=TCustomSQLDataSet TSQLResolver=TCustomResolver TSqlServerMethod=TCustomSQLDataSet ' +
    'TSQLStoredProc=TCustomSQLDataSet TSQLTable=TCustomSQLDataSet TSQLTimeStampField=TField TSQLTimeStampOffsetField=TSQLTimeStampField ' +
    'TSQLUpdateObject=TDataSetUpdateObject TStackPanel=TCustomStackPanel TStaticText=TCustomStaticText TStatusBar=TCustomStatusBar ' +
    'TStoredProc=TDBDataSet TStringField=TField TStringGrid=TDrawGrid TTabbedNotebook=TCustomTabControl TTabControl=TCustomTabControl ' +
    'TTabDockPanel=TPanel TTable=TDBDataSet TTabPage=TWinControl TTabSet=TCustomControl TTabSheet=TWinControl TTaskDialog=TCustomTaskDialog ' +
    'TTaskMessageDialog=TCustomTaskDialog TTimeField=TDateTimeField TTimer=TComponent TTimerSpeedButton=TSpeedButton ' +
    'TToggleSwitch=TCustomToggleSwitch TToolBar=TToolWindow TToolButton=TGraphicControl TToolDockForm=TCustomDockForm TToolWindow=TWinControl ' +
    'TTrackBar=TWinControl TTrayIcon=TCustomTrayIcon TTreeView=TCustomTreeView TUnsignedAutoIncField=TLongWordField TUpdateSQL=TSQLUpdateObject ' +
    'TUpDown=TCustomUpDown TValueListEditor=TCustomDrawGrid TVarBytesField=TBytesField TVariantField=TField TWideMemoField=TBlobField ' +
    'TWideStringField=TStringField TWinControl=TControl TWindowAction=TAction TWindowArrange=TWindowAction TWindowCascade=TWindowAction ' +
    'TWindowClose=TWindowAction TWindowMinimizeAll=TWindowAction TWindowTileHorizontal=TWindowAction TWindowTileVertical=TWindowAction ' +
    'TWordField=TIntegerField TXPManifest=TComponent';

type
  TPropsOfClass = record
    ClsName: string;
    Props  : string; { name=default, .. }
  end;

const
  STANDARD_PROPS: array[0..27] of TPropsOfClass = (
    (ClsName: 'TLabel'; Props: 'AutoSize=True,WordWrap=False,Caption=,Layout=tlTop,Alignment=taLeftJustify,ShowAccelChar=True'),
    (ClsName: 'TDBText'; Props: 'AutoSize=False,WordWrap=False'),
    (ClsName: 'TStaticText'; Props: 'AutoSize=True,BorderStyle=sbsNone,Caption='),
    (ClsName: 'TButton'; Props: 'Caption='),
    (ClsName: 'TBitBtn'; Props: 'Caption='),
    (ClsName: 'TSpeedButton'; Props: 'Caption='),
    (ClsName: 'TCheckBox'; Props: 'Caption=,Alignment=taRightJustify'),
    (ClsName: 'TRadioButton'; Props: 'Caption=,Alignment=taRightJustify'),
    (ClsName: 'TDBCheckBox'; Props: 'Caption=,Alignment=taRightJustify'),
    (ClsName: 'TGroupBox'; Props: 'Caption='),
    (ClsName: 'TRadioGroup'; Props: 'Caption='),
    (ClsName: 'TPanel'; Props: 'AutoSize=False,BevelInner=bvNone,BevelOuter=bvRaised,BevelWidth=1,BorderWidth=0,BorderStyle=bsNone,Caption='),
    (ClsName: 'TEdit'; Props: 'AutoSize=True,BorderStyle=bsSingle'),
    (ClsName: 'TMaskEdit'; Props: 'AutoSize=True,BorderStyle=bsSingle'),
    (ClsName: 'TDBEdit'; Props: 'AutoSize=True,BorderStyle=bsSingle'),
    (ClsName: 'TMemo'; Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TDBMemo'; Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TComboBox'; Props: ''),
    (ClsName: 'TDBComboBox'; Props: ''),
    (ClsName: 'TListBox'; Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TDBGrid'; Props: 'BorderStyle=bsSingle'),
    (ClsName: 'TPageControl'; Props: ''),
    (ClsName: 'TTabSheet'; Props: ''),
    (ClsName: 'TBevel'; Props: ''),
    (ClsName: 'TShape'; Props: ''),
    (ClsName: 'TSplitter'; Props: 'Align=alLeft'),
    (ClsName: 'TStatusBar'; Props: 'Align=alBottom'),
    (ClsName: 'TToolBar'; Props: 'Align=alTop,AutoSize=False'));

var
  GAncestors: TDictionary<string, string>;

function StandardAncestor(const pClass: string): string;
begin
  if not GAncestors.TryGetValue(LowerCase(pClass.Substring(pClass.LastIndexOf('.') + 1)), Result) then
    Result:= '';
end;

function StandardProps(const pClass: string; out pProps: string): Boolean;
begin
  pProps:= '';
  Result:= False;
  for var Row: TPropsOfClass in STANDARD_PROPS do
    if SameText(Row.ClsName, pClass) then
    begin
      pProps:= Row.Props;
      Exit(True);
    end;
end;

procedure FillAncestors;
begin
  for var Entry in string(STANDARD_CLASSES).Split([' ']) do
  begin
    var Names:= Entry.Split(['=']);
    GAncestors.Add(LowerCase(Names[0]), Names[1]);
  end;
end;

initialization
  GAncestors:= TDictionary<string, string>.Create;
  FillAncestors;

finalization
  GAncestors.Free;

end.