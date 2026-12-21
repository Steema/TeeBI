object Demo: TDemo
  Caption = 'TeeBI | Doble clic per baixar al detall'
  Position = poScreenCenter
  ClientWidth = 980
  ClientHeight = 640
  OnCreate = FormCreate
  object Source: TComboBox
    Align = alTop
    Style = csDropDownList
    OnChange = ChangeSource
  end
  object Composer: TBIComposer
    Align = alClient
  end
end
