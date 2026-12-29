{{- define "pulsecheck.selectorLabels" -}}
app.kubernetes.io/name: pulsecheck
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{- define "pulsecheck.labels" -}}
{{ include "pulsecheck.selectorLabels" . }}
app.kubernetes.io/version: {{ .Values.image.tag | default .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end }}
