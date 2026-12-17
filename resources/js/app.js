import './bootstrap.js';
import '@coreui/coreui/dist/js/coreui.bundle.min.js';

// jQuery is loaded by the main layout only; pages like login don't include it.
if (window.$) {
    $(function () {
        $('[data-toggle="tooltip"]').tooltip()
    })
}

