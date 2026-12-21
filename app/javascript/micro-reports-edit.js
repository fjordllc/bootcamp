import Bootcamp from 'bootcamp'
import MarkdownInitializer from 'markdown-initializer'
import TextareaInitializer from 'textarea-initializer'

document.addEventListener('DOMContentLoaded', () => {
  const microReports = document.querySelectorAll('.micro-report')
  if (microReports.length === 0) return

  microReports.forEach((microReport) => {
    const microReportId = microReport.dataset.micro_report_id
    const microReportContent = microReport.dataset.micro_report_content
    TextareaInitializer.initialize(`#js-comment-${microReportId}`)
    let savedMicroReport = ''

    const microReportDisplay = microReport.querySelector(
      '.micro-report-display'
    )
    const microReportEditor = microReport.querySelector('.micro-report-editor')

    const microReportDisplayContent =
      microReportDisplay.querySelector('.a-short-text')
    const microReportEditorPreview = microReportEditor.querySelector(
      '.a-markdown-input__preview'
    )
    const editorTextarea = microReportEditor.querySelector(
      '.a-markdown-input__textarea'
    )

    const markdownInitializer = new MarkdownInitializer()
    if (microReportContent) {
      microReportDisplayContent.innerHTML =
        markdownInitializer.render(microReportContent)
      microReportEditorPreview.innerHTML =
        markdownInitializer.render(microReportContent)
    }

    const modalElements = [microReportDisplay, microReportEditor]
    const editButton = microReportDisplay.querySelector('.js-editor-button')
    if (editButton) {
      editButton.addEventListener('click', () => {
        if (!savedMicroReport) {
          savedMicroReport = editorTextarea.value
        }
        toggleVisibility(modalElements, 'is-hidden')
      })
    }
    const saveButton = microReportEditor.querySelector('.js-save-button')
    const errorMessage = microReportEditor.querySelector(
      '.js-micro-report-error'
    )
    if (saveButton) {
      saveButton.addEventListener('click', async () => {
        const content = editorTextarea.value
        errorMessage.hidden = true
        if (content.trim() === '') {
          errorMessage.textContent = '分報の内容を入力してください。'
          errorMessage.hidden = false
          return
        }

        saveButton.disabled = true
        let response
        try {
          response = await updateMicroReport(microReportId, content)
        } catch (error) {
          if (!(error instanceof TypeError)) throw error

          showSaveError(errorMessage)
          return
        } finally {
          saveButton.disabled = false
        }

        if (!response.ok) {
          showSaveError(errorMessage)
          return
        }

        savedMicroReport = content
        microReportDisplayContent.innerHTML =
          markdownInitializer.render(content)
        toggleVisibility(modalElements, 'is-hidden')
      })
    }

    const cancelButton = microReportEditor.querySelector('.js-cancel-button')
    if (cancelButton) {
      cancelButton.addEventListener('click', () => {
        toggleVisibility(modalElements, 'is-hidden')
        editorTextarea.value = savedMicroReport
        microReportEditorPreview.innerHTML =
          markdownInitializer.render(savedMicroReport)
      })
    }

    editorTextarea.addEventListener('input', () => {
      microReportEditorPreview.innerHTML = markdownInitializer.render(
        editorTextarea.value
      )
    })

    const editTab = microReportEditor.querySelector('.js-edit-tab')
    const editorTabContent = microReportEditor.querySelector('.is-editor')
    const previewTab = microReportEditor.querySelector('.js-preview-tab')
    const previewTabContent = microReportEditor.querySelector('.is-preview')
    const tabElements = [
      editTab,
      editorTabContent,
      previewTab,
      previewTabContent
    ]
    editTab.addEventListener('click', () =>
      toggleVisibility(tabElements, 'is-active')
    )
    previewTab.addEventListener('click', () =>
      toggleVisibility(tabElements, 'is-active')
    )
  })

  function toggleVisibility(elements, className) {
    elements.forEach((element) => {
      element.classList.toggle(className)
    })
  }

  function updateMicroReport(microReportId, content) {
    const params = {
      id: microReportId,
      micro_report: { content }
    }
    const url = `/api/micro_reports/${microReportId}`
    return Bootcamp.patch(url, params)
  }

  function showSaveError(element) {
    element.textContent =
      '保存できませんでした。内容を確認して、もう一度お試しください。'
    element.hidden = false
  }
})
